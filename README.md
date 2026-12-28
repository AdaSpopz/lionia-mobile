# Lionia Mobile (Android)

Aplicativo Android do **Lionia** em Flutter, integrado ao mesmo banco **Supabase (`prod`)** do Lionia Desktop com criptografia ponta a ponta (`AES-256-GCM` `enc2$` + `PBKDF2-HMAC-SHA256`).

## Como gerar o `.apk`
1. No GitHub (`Settings -> Secrets and variables -> Actions`), adicione `SUPABASE_URL` e `SUPABASE_ANON_KEY` do projeto de produção.
2. Publique uma tag SemVer (ex.: `git tag v1.0.0 && git push origin v1.0.0`) para o GitHub Actions gerar e anexar `lionia-mobile.apk` no Release.
3. Para rodar localmente com Flutter instalado:
   ```bash
   flutter create --platforms=android .
   flutter pub get
   flutter run --dart-define=SUPABASE_URL=https://... --dart-define=SUPABASE_ANON_KEY=...
   ```
