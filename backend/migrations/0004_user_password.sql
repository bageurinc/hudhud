-- Login email + kata sandi (Hudhud): hash PBKDF2-SHA256, disimpan "iterasi:salt:hash" (base64)
ALTER TABLE users ADD COLUMN password_hash TEXT;
