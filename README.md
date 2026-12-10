# Find Gems

**Feature-based RubyGem Discovery & Documentation Platform** built with **Ruby on Rails 8**, **Hotwire (Turbo + Stimulus)**, **Tailwind CSS**, and **PostgreSQL** (`tsvector` + GIN + `pg_trgm`).

## Features

- **Search by Engineering Problem or Feature:** Weighted PostgreSQL full-text search (`tsvector` + `pg_trgm` + `FeatureTag` relevance ranking) plus **live RubyGems.org API search** (`https://rubygems.org/api/v1/search.json`) across the full RubyGems ecosystem.
- **Live RubyGems.org Metadata Sync:** `RubygemsSyncService` + `SyncGemMetadataJob` / `SyncAllGemsJob` + `bin/rails gems:sync_all` syncs versions, total downloads, release dates, and repository/docs links.
- **Slide-Over Quick Guides & Full Docs:** Turbo Frame slide-over drawer and SEO-friendly gem pages with Rouge syntax-highlighted Markdown, one-click `bundle add` copy, and **Rails Built-In Alternative** comparisons.
- **Side-by-Side Comparison (`/compare`):** Compare up to 3 gems side-by-side (downloads, versions, install commands, trade-offs, and Rails built-in alternatives).
- **6 UI Themes & Light/Dark Mode:** Instant theme switcher supporting **Claymorphism**, **Glassmorphism**, **Paperism**, **Retro**, **Neumorphism**, and **Minimalist**, each with Light and Dark modes plus theme-matched favicons.
- **Open Access:** Zero login or signup friction.

## Tech Stack

- Ruby 3.3+ / Rails 8.1
- PostgreSQL 16 (`pg_trgm` extension + weighted `tsvector` GIN indexes)
- Hotwire (Turbo Frames, Turbo Streams, Stimulus) & Tailwind CSS v4
- Solid Queue / Solid Cache / Solid Cable
- Redcarpet + Rouge for Markdown and syntax highlighting

## Local Setup

```bash
bundle install
bin/rails db:create db:migrate db:seed
bin/dev
```

Visit `http://localhost:3000`.

### Sync Live RubyGems.org Metadata

```bash
bin/rails gems:sync_all
```

### Run Tests

```bash
bin/rails test
```
