import { afterEach, beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';
import { sign } from 'hono/jwt';
import app from '../src/index';
import { googleKeys, firebaseKeys } from '../src/routes/auth';
import { GoogleJwk } from '../src/helpers/google';
import { createD1 } from './d1';

const SECRET = 'test-secret';
const CLIENT_ID = 'web-client.apps.googleusercontent.com';
let env: any;

const enc = (o: unknown) => Buffer.from(JSON.stringify(o)).toString('base64url');

let keyPair: CryptoKeyPair;
let jwk: GoogleJwk;

beforeAll(async () => {
  keyPair = (await crypto.subtle.generateKey(
    { name: 'RSASSA-PKCS1-v1_5', modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: 'SHA-256' },
    true,
    ['sign', 'verify']
  )) as CryptoKeyPair;
  jwk = { ...(await crypto.subtle.exportKey('jwk', keyPair.publicKey)), kid: 'k1' } as GoogleJwk;
});

const googleToken = async (claims: Record<string, unknown> = {}, signer = keyPair.privateKey) => {
  const head = enc({ alg: 'RS256', kid: 'k1', typ: 'JWT' });
  const body = enc({
    iss: 'https://accounts.google.com',
    aud: CLIENT_ID,
    sub: 'g-123',
    email: 'aisyah@example.com',
    email_verified: true,
    name: 'Aisyah Rahma',
    picture: 'https://lh3.googleusercontent.com/a/x',
    exp: Math.floor(Date.now() / 1000) + 600,
    ...claims,
  });
  const sig = await crypto.subtle.sign('RSASSA-PKCS1-v1_5', signer, new TextEncoder().encode(`${head}.${body}`));
  return `${head}.${body}.${Buffer.from(sig).toString('base64url')}`;
};

const userToken = (id: number) =>
  sign({ sub: String(id), exp: Math.floor(Date.now() / 1000) + 600 }, SECRET);

const req = (path: string, init: RequestInit = {}) => app.request(`http://w/api/v1${path}`, init, env);
const json = (method: string, data: unknown, token?: string): RequestInit => ({
  method,
  headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}) },
  body: JSON.stringify(data),
});

beforeEach(() => {
  env = { DB: createD1(), JWT_SECRET: SECRET, GOOGLE_CLIENT_IDS: CLIENT_ID, FIREBASE_PROJECT_ID: 'hudhud-test', DASHBOARD_ADMIN_PROFILE_URL: 'https://admin.test/me' };
  googleKeys.fetch = async () => [jwk];
  firebaseKeys.fetch = async () => [jwk];
});
afterEach(() => vi.unstubAllGlobals());

describe('CMS', () => {
  it('menolak token login pengguna biasa', async () => {
    vi.stubGlobal('fetch', vi.fn(async () => new Response('{}', { status: 401 })));
    for (const path of ['/cms/doa', '/cms/artikel']) {
      const res = await req(path, json('POST', { judul: 'x' }, await userToken(1)));
      expect(res.status).toBe(401);
    }
  });
});

describe('auth/register', () => {
  it('tidak memasang kata sandi ke akun Google', async () => {
    await env.DB.prepare("INSERT INTO users (google_id, name, email, photo) VALUES ('g-1', 'A', 'a@example.com', '')").run();
    const res = await req('/auth/register', json('POST', { name: 'Penyusup', email: 'a@example.com', password: 'rahasia123' }));
    expect(res.status).toBe(409);
    const row = await env.DB.prepare("SELECT password_hash, name FROM users WHERE email = 'a@example.com'").first();
    expect(row).toEqual({ password_hash: null, name: 'A' });
  });

  it('mendaftarkan email baru', async () => {
    const res = await req('/auth/register', json('POST', { name: 'Baru', email: 'baru@example.com', password: 'rahasia123' }));
    expect(res.status).toBe(201);
  });
});

describe('auth/google', () => {
  it('membuat akun dan menerbitkan JWT dari ID token sah', async () => {
    const res = await req('/auth/google', json('POST', { id_token: await googleToken() }));
    expect(res.status).toBe(200);
    const body: any = await res.json();
    expect(body.data.user).toMatchObject({ nama: 'Aisyah Rahma', email: 'aisyah@example.com' });
    expect(body.data.token).toBeTypeOf('string');
    // /progress menerima token itu.
    const p = await req('/progress', { headers: { Authorization: `Bearer ${body.data.token}` } });
    expect(p.status).toBe(200);
  });

  it('POST /profile ikut wajib ID token', async () => {
    const res = await req('/profile', json('POST', { name: 'X', email: 'aisyah@example.com', photo: '' }));
    expect(res.status).toBe(401);
    expect(await env.DB.prepare('SELECT COUNT(*) AS n FROM users').first('n')).toBe(0);
  });

  it.each([
    ['aud lain', { aud: 'lain.apps.googleusercontent.com' }],
    ['kedaluwarsa', { exp: 1000 }],
    ['email belum terverifikasi', { email_verified: false }],
    ['iss palsu', { iss: 'https://evil.example' }],
  ])('menolak token: %s', async (_n, claims) => {
    const res = await req('/auth/google', json('POST', { id_token: await googleToken(claims) }));
    expect(res.status).toBe(401);
  });

  it('menolak tanda tangan dari kunci lain', async () => {
    const other = (await crypto.subtle.generateKey(
      { name: 'RSASSA-PKCS1-v1_5', modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: 'SHA-256' },
      true,
      ['sign', 'verify']
    )) as CryptoKeyPair;
    const res = await req('/auth/google', json('POST', { id_token: await googleToken({}, other.privateKey) }));
    expect(res.status).toBe(401);
  });

  it('menautkan akun email yang sudah ada', async () => {
    await req('/auth/register', json('POST', { name: 'Aisyah', email: 'aisyah@example.com', password: 'rahasia123' }));
    const res = await req('/auth/google', json('POST', { id_token: await googleToken() }));
    expect(res.status).toBe(200);
    expect(await env.DB.prepare('SELECT COUNT(*) AS n FROM users').first('n')).toBe(1);
    expect(await env.DB.prepare("SELECT google_id FROM users").first('google_id')).toBe('g-123');
  });

  it('503 bila GOOGLE_CLIENT_IDS belum diisi', async () => {
    env.GOOGLE_CLIENT_IDS = '';
    const res = await req('/auth/google', json('POST', { id_token: await googleToken() }));
    expect(res.status).toBe(503);
  });
});

describe('auth/firebase', () => {
  const fbToken = (claims: Record<string, unknown> = {}, signer = keyPair.privateKey) =>
    googleToken(
      {
        iss: 'https://securetoken.google.com/hudhud-test',
        aud: 'hudhud-test',
        sub: 'fb-uid-1',
        firebase: { sign_in_provider: 'google.com', identities: { 'google.com': ['g-123'] } },
        ...claims,
      },
      signer
    );

  it('masuk dengan token Firebase dan mengenali pengguna lama lewat ID Google', async () => {
    await env.DB.prepare("INSERT INTO users (google_id, name, email, photo) VALUES ('g-123', 'Lama', 'aisyah@example.com', '')").run();
    const res = await req('/auth/firebase', json('POST', { id_token: await fbToken() }));
    expect(res.status).toBe(200);
    const body: any = await res.json();
    expect(body.data.user).toMatchObject({ nama: 'Lama', email: 'aisyah@example.com' });
    expect(await env.DB.prepare('SELECT COUNT(*) AS n FROM users').first('n')).toBe(1);
  });

  it('membuat akun baru', async () => {
    const res = await req('/auth/firebase', json('POST', { id_token: await fbToken() }));
    expect(res.status).toBe(200);
    expect(await env.DB.prepare('SELECT google_id FROM users').first('google_id')).toBe('g-123');
  });

  it.each([
    ['project lain', { aud: 'lain', iss: 'https://securetoken.google.com/lain' }],
    ['iss Google biasa', { iss: 'https://accounts.google.com' }],
    ['bukan provider Google', { firebase: { sign_in_provider: 'password', identities: {} } }],
    ['kedaluwarsa', { exp: 1000 }],
  ])('menolak token: %s', async (_n, claims) => {
    const res = await req('/auth/firebase', json('POST', { id_token: await fbToken(claims) }));
    expect(res.status).toBe(401);
  });

  it('503 bila FIREBASE_PROJECT_ID belum diisi', async () => {
    env.FIREBASE_PROJECT_ID = '';
    const res = await req('/auth/firebase', json('POST', { id_token: await fbToken() }));
    expect(res.status).toBe(503);
  });
});

describe('profile', () => {
  beforeEach(async () => {
    await env.DB.prepare("INSERT INTO users (id, name, email, photo) VALUES (1, 'Satu', '1@example.com', 'https://x/1.png'), (2, 'Dua', '2@example.com', '')").run();
  });

  it('PUT tanpa login ditolak', async () => {
    const res = await req('/profile/1', json('PUT', { nama: 'Dibajak' }));
    expect(res.status).toBe(401);
  });

  it('PUT profil orang lain ditolak', async () => {
    const res = await req('/profile/2', json('PUT', { nama: 'Dibajak' }, await userToken(1)));
    expect(res.status).toBe(403);
    expect(await env.DB.prepare('SELECT name FROM users WHERE id = 2').first('name')).toBe('Dua');
  });

  it('PUT profil sendiri, foto kosong mempertahankan foto lama', async () => {
    const res = await req('/profile/1', json('PUT', { nama: 'Satu Baru', photo: '' }, await userToken(1)));
    expect(res.status).toBe(200);
    expect(await env.DB.prepare('SELECT name, photo FROM users WHERE id = 1').first()).toEqual({
      name: 'Satu Baru',
      photo: 'https://x/1.png',
    });
  });

  it('unggah foto ke R2', async () => {
    const put = vi.fn(async () => ({}));
    env.MEDIA_BUCKET = { put };
    const res = await req('/profile/photo', {
      method: 'POST',
      headers: { 'Content-Type': 'image/png', Authorization: `Bearer ${await userToken(1)}` },
      body: new Uint8Array([137, 80, 78, 71]),
    });
    expect(res.status).toBe(200);
    expect(put).toHaveBeenCalledOnce();
    const photo = await env.DB.prepare('SELECT photo FROM users WHERE id = 1').first('photo');
    expect(photo).toMatch(/^http:\/\/w\/media\/avatar\/1-\d+\.png$/);
  });

  it('unggah foto tanpa login ditolak', async () => {
    const res = await req('/profile/photo', { method: 'POST', headers: { 'Content-Type': 'image/png' }, body: new Uint8Array([1]) });
    expect(res.status).toBe(401);
  });
});
