# Supabase

This directory holds the local configuration for your Supabase project, along with the migrations, functions, and seed data you add over time. Commit it to version control, but leave out local CLI state such as `.temp/` and any file with secrets, like `functions/.env`.

Run `supabase --help` to see what the CLI can do, or read the [local development guide](https://supabase.com/docs/guides/local-development).

[Supabase](https://supabase.com) is an open source Postgres development platform.

## Local WEBP Scripture seed

`seed.sql` loads the 66-book World English Bible Protestant Edition (WEBP)
into the local Scripture tables. It is generated from eBible.org's
[official USFM archive](https://ebible.org/Scriptures/engwebp_usfm.zip).
eBible.org dedicates WEBP to the public domain; the translation name is a
trademark, and the source asks that modified text not be called WEB.

To regenerate the seed, extract the official archive and run:

```powershell
node scripts\import_webp_usfm.js <path-to-extracted-usfm-directory>
```

The generator keeps verse text and omits USFM layout markup and footnotes.
It also omits five empty markers present in the source (Luke 17:36, Acts 8:37,
Acts 15:34, Acts 24:7, and Romans 16:25) rather than creating blank verses.
`seed.sql` is configured for local database resets; it is not a schema
migration. Do not use a remote database command to apply this local seed.
