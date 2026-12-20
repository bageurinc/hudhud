// Bindings interface for Cloudflare Workers Environment
export type Env = {
  DB: D1Database;
  MEDIA_BUCKET?: R2Bucket;
  ENVIRONMENT: string;
  JWT_SECRET: string;
  DASHBOARD_ADMIN_PROFILE_URL?: string;
  /** OAuth client ID Google yang boleh jadi `aud` ID token, dipisah koma. */
  GOOGLE_CLIENT_IDS?: string;
};
