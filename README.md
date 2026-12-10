# Diario a tavola

Sito statico (un solo `index.html`) per annotare ristoranti e foto. Dati e foto su Supabase, pubblicazione su GitHub Pages.

## Configurazione (una volta sola)
1. Crea un progetto su supabase.com (piano gratuito).
2. **Authentication > Users > Add user**: crea il tuo utente (email + password, spunta "Auto confirm").
3. **SQL Editor**: incolla `supabase/setup.sql`, togli il commento all'ultimo INSERT con la tua email, esegui.
4. **Authentication > Sign In / Providers > Email**: disattiva "Allow new users to sign up" così nessun altro può registrarsi.
5. **Project Settings > API**: copia "Project URL" e la chiave "anon public" dentro `config.js`.
6. Su GitHub: **Settings > Secrets and variables > Actions** aggiungi `SUPABASE_URL` e `SUPABASE_ANON_KEY` (stessi valori) per l'automazione anti-pausa.
7. **Settings > Pages**: pubblica dal branch principale, cartella root.

## Sicurezza
Tutti possono leggere; solo l'utente registrato in `proprietari` può scrivere o caricare foto (regole RLS nel database).
