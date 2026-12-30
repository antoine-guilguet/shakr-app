# Shakr

AI cocktail companion: find, create and save cocktail recipes, by voice or by hand.

## Stack

Rails 8.1 (Ruby version in `.ruby-version`), PostgreSQL, Hotwire with import maps, Tailwind CSS 4, Devise,
and the OpenAI API (chat for recipe generation, Realtime over WebRTC for the voice assistant).

## Setup

```sh
cp .env.example .env   # then fill in OPENAI_API_KEY
bin/setup              # installs gems, prepares the database, starts the app
```

The app runs on http://localhost:3000. Use `bin/dev` for later starts.

`db/seeds.rb` is not versioned. If you have a copy, load it with `bin/rails db:seed`.

## Environment variables

In development, every Rails command loads `.env` (never commit it). Restart the app after a change.
Tests do not load it. In production, set the variables on the host, along with `RAILS_MASTER_KEY`.

| Variable | Default |
| --- | --- |
| `OPENAI_API_KEY` | required for AI features |
| `OPENAI_MODEL` | `gpt-5.1` |
| `OPENAI_REALTIME_MODEL` | `gpt-realtime` |
| `OPENAI_TRANSCRIBE_MODEL` | `gpt-transcribe` |
| `OPENAI_API_BASE` | `https://api.openai.com/v1` |
| `DATABASE_URL` | production only |
| `SIGNUP_CODE` | invitation code asked at sign-up. Without it, sign-up is closed in production and open elsewhere |
| `RESEND_API_KEY` | production only, sends the password reset emails |
| `MAILER_FROM` | `Shakr <onboarding@resend.dev>`, which only reaches the owner of the Resend account. Use a domain verified on Resend to reach everyone |
| `APP_HOST` | host used in email links, defaults to Railway's `RAILWAY_PUBLIC_DOMAIN` |

## Code map

- `app/agents`: tools the voice assistant can call, exposed at `POST /agent/tools/:name`
- `app/services`: recipe search, creation, update or fork, and OpenAI calls
- `app/javascript/lib/voice_session.js`: WebRTC connection to OpenAI and tool calls
- `app/javascript/lib/conversation.js`: current conversation, kept alive across pages
- `app/javascript/controllers/voice_agent_controller.js`: immersive screens, one per moment
- `app/javascript/controllers/voice_dock_controller.js`: microphone shown in the recipe book

## Checks

```sh
bin/rails test
bin/rubocop
bin/brakeman
bin/importmap audit
```
