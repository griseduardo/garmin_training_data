# Garmin Training Data

A Rails API that imports the activity types and activities of a Garmin Connect account through the Garmin Connect Personal API, stores them in PostgreSQL and lists them as JSON.

## Stack

- Ruby 4.0.10
- Rails 8.1 in API mode
- PostgreSQL 19
- Faraday, the HTTP client for the Garmin Connect Personal API
- Docker Compose for the development environment
- RSpec with FactoryBot and WebMock for the tests
- RuboCop (Rails Omakase) for the lint

## Running the app

You need Docker with Docker Compose and a Garmin Connect account.

### 1. Create your Personal API Key

1. Go to the Personal API Key page while logged in to your [Garmin Connect Web account](https://connect.garmin.com/app/settings/personalApiToken)
2. Select Create Key
3. Read and Accept the Terms and Conditions
4. Choose an expiration period
5. Select Create
6. For your security, the key will only be displayed once so copy, save, and protect the key like a password
7. Select Done

### 2. Configure the key

Create a `.env` file at the repository root holding the line:

```
GARMIN_API_KEY=<your-key>
```

Replace `<your-key>` with the key you copied. The `.env` file is ignored by git, so the key stays on your machine. Docker Compose reads it and hands `GARMIN_API_KEY` to the app.

### 3. Start the app

```bash
docker compose up --build
```

The first start prepares the database, imports the activity types and activities of your account, and serves the app on `http://localhost:3000`. Later starts skip the import when activity types are already stored.

Check that the app is up:

```bash
curl -i http://localhost:3000/up
```

It answers `200 OK`.

### 4. Stop the app

```bash
docker compose down
```

The database lives in the `postgres_data` volume and survives a restart.

## Endpoints

Every endpoint, with its parameters, responses and errors, is documented in [docs/api.md](docs/api.md).

## Tests and lint

Run the tests:

```bash
docker compose run --rm -e RAILS_ENV=test web bash -c "bin/rails db:prepare && bundle exec rspec"
```

Run the lint:

```bash
docker compose run --rm --no-deps web bin/rubocop
```
