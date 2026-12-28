# Lionia Mobile (Android)

Aplicativo Android do **Lionia** em Flutter, integrado ao mesmo banco **Supabase (`prod`)** do Lionia Desktop com criptografia ponta a ponta (`AES-256-GCM` `enc2$` + `PBKDF2-HMAC-SHA256`).

## Como gerar o `.apk` (`prod` e `homolog`)
1. No GitHub (`Settings -> Secrets and variables -> Actions`), adicione:
   - **Produção:** `SUPABASE_URL` e `SUPABASE_ANON_KEY`
   - **Homologação:** `SUPABASE_HOMOLOG_URL` e `SUPABASE_HOMOLOG_ANON_KEY`
2. Publique uma tag SemVer:
   - `v1.0.0` → gera `lionia-mobile.apk` (`prod`)
   - `v1.0.0-homolog` (ou push na branch `homolog`) → gera `lionia-mobile-homolog.apk` (`homolog`)
3. Para rodar localmente com Flutter instalado:
   ```bash
   flutter create --platforms=android .
   flutter pub get
   flutter run --dart-define=LIONIA_ENV=homolog --dart-define=SUPABASE_URL=https://... --dart-define=SUPABASE_ANON_KEY=...
   ```
