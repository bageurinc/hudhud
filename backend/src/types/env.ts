// Bindings interface for Cloudflare Workers Environment
export type Env = {
  DB: D1Database;
  MEDIA_BUCKET?: R2Bucket;
  /** Static assets (CMS di /fe/cms). Tidak ada di tes. */
  ASSETS?: Fetcher;
  ENVIRONMENT: string;
  JWT_SECRET: string;
  DASHBOARD_ADMIN_PROFILE_URL?: string;
  /** Secret token admin untuk app CMS (cms/). Opsional; tanpa ini hanya jalur dashboard-admin. */
  CMS_ADMIN_TOKEN?: string;
  /** OAuth client ID Google yang boleh jadi `aud` ID token, dipisah koma. */
  GOOGLE_CLIENT_IDS?: string;
  /** ID project Firebase (aud token Firebase Auth). */
  FIREBASE_PROJECT_ID?: string;
};
