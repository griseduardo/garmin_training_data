# API

The app serves JSON on `http://localhost:3000`. The listing endpoints read only the database. The sync endpoints call the Garmin Connect Personal API with the key in the `GARMIN_API_KEY` environment variable, set in `.env` as `GARMIN_API_KEY=<your-key>`, and write what Garmin returns to the database.

Parameters go in the query string or in the request body (form or JSON). Every error answers a JSON object with one `error` field:

```json
{"error": "activity_type_id must be an integer"}
```

| Method | Path | What it does |
| --- | --- | --- |
| `GET` | [`/up`](#get-up) | Tells whether the app is up |
| `GET` | [`/activity_types`](#get-activity_types) | Lists the stored activity types |
| `POST` | [`/activity_types/sync`](#post-activity_typessync) | Imports the activity types from Garmin |
| `GET` | [`/activities`](#get-activities) | Lists the stored activities |
| `POST` | [`/activities/sync`](#post-activitiessync) | Imports the activities of one activity type from Garmin |

## GET /up

Tells whether the app boots without exceptions. It takes no parameter.

| Status | When | Body |
| --- | --- | --- |
| `200` | The app boots without exceptions | An HTML page with a green background; with `Accept: application/json`, `{"status": "up", "timestamp": "<ISO 8601 time>"}` |
| `500` | The app raises an exception while answering | An HTML page with a red background; with `Accept: application/json`, `{"status": "down", "timestamp": "<ISO 8601 time>"}` |

```bash
curl -i http://localhost:3000/up
```

## GET /activity_types

Lists the stored activity types, ordered by `key`. It makes no request to Garmin.

| Parameter | Required | Values | Default |
| --- | --- | --- | --- |
| `with_activities` | no | The string `true` or the string `false`; a JSON boolean is refused | `false` |

- `with_activities=false` lists every stored activity type.
- `with_activities=true` lists only the activity types that have at least one stored activity. When no activity is stored, it lists every activity type.

| Field | Type | Description |
| --- | --- | --- |
| `key` | string | The Garmin key of the activity type, unique |
| `parent_key` | string or `null` | The `key` of the parent activity type; `null` for a top-level type |

```bash
curl http://localhost:3000/activity_types?with_activities=true
```

```json
[
  {"key": "cycling", "parent_key": null},
  {"key": "running", "parent_key": null},
  {"key": "trail_running", "parent_key": "running"}
]
```

An empty database answers `[]`.

| Status | When | Body |
| --- | --- | --- |
| `200` | Always, unless the parameter is invalid | The array above |
| `400` | `with_activities` is given with any value other than the string `true` or the string `false`, the empty string and a JSON boolean included | `{"error": "with_activities must be true or false"}` |

## POST /activity_types/sync

Imports the activity types of the Garmin account. It takes no parameter.

- A type whose `key` is not stored is created.
- A stored type gets the `parent_key` Garmin returns for its `key`.
- A stored type that Garmin no longer returns is kept unchanged.

```bash
curl -X POST http://localhost:3000/activity_types/sync
```

```json
{"synced": 3}
```

`synced` is the number of activity types Garmin returned.

| Status | When | Body |
| --- | --- | --- |
| `200` | The activity types were imported | `{"synced": <number of types Garmin returned>}` |
| `500` | `GARMIN_API_KEY` is missing or empty; no request is sent to Garmin | `{"error": "GARMIN_API_KEY is not set"}` |
| `500` | `GARMIN_API_KEY` holds a line break; no request is sent to Garmin | `{"error": "GARMIN_API_KEY is invalid"}` |
| `502` | Garmin answers a list with an element that is not an object, a `key` that is not a non-empty string, a `parent` that is neither a string nor `null`, or the same `key` twice; nothing is written | `{"error": "Garmin activity types response is invalid"}` |
| `502` | Garmin fails; nothing is written | One of the [Garmin failures](#garmin-failures) |

## GET /activities

Lists the stored activities, newest first by `start_time_local`; activities with the same start time are ordered by `activity_id`, highest first. It makes no request to Garmin.

| Parameter | Required | Values | Default |
| --- | --- | --- | --- |
| `activity_type_id` | no | Digits only, the id of a stored activity type (the `activity_type_id` field below) | every activity |

`activity_type_id` keeps only the activities linked to that activity type. An id with no activities, or with no stored activity type, answers `[]`.

| Field | Type | Description |
| --- | --- | --- |
| `activity_id` | integer | The Garmin id of the activity, unique |
| `activity_name` | string or `null` | The name of the activity |
| `description` | string or `null` | The description of the activity |
| `start_time_local` | string or `null` | The local start time, as `YYYY-MM-DD HH:MM:SS` |
| `distance` | number or `null` | The distance, as Garmin returns it |
| `duration` | number or `null` | The duration, as Garmin returns it |
| `elevation_gain` | number or `null` | The elevation gain, as Garmin returns it |
| `elevation_loss` | number or `null` | The elevation loss, as Garmin returns it |
| `average_speed` | number or `null` | The average speed, as Garmin returns it |
| `max_speed` | number or `null` | The maximum speed, as Garmin returns it |
| `calories` | number or `null` | The calories burned |
| `average_hr` | number or `null` | The average heart rate |
| `max_hr` | number or `null` | The maximum heart rate |
| `is_pr` | boolean or `null` | Whether the activity holds a personal record |
| `type_id` | integer or `null` | The Garmin id of the activity type |
| `type_key` | string or `null` | The Garmin key of the activity type |
| `parent_type_id` | integer or `null` | The Garmin id of the parent activity type |
| `activity_type_id` | integer | The id of the stored activity type the activity is linked to, by `type_key` |

```bash
curl http://localhost:3000/activities?activity_type_id=2
```

```json
[
  {
    "activity_id": 21000000001,
    "activity_name": "Morning Run",
    "description": "Easy pace",
    "start_time_local": "2026-08-31 07:01:18",
    "distance": 10012.5,
    "duration": 3120.4,
    "elevation_gain": 85.0,
    "elevation_loss": 83.0,
    "average_speed": 3.209,
    "max_speed": 4.1,
    "calories": 712.0,
    "average_hr": 148.0,
    "max_hr": 171.0,
    "is_pr": false,
    "type_id": 1,
    "type_key": "running",
    "parent_type_id": 17,
    "activity_type_id": 2
  }
]
```

| Status | When | Body |
| --- | --- | --- |
| `200` | Always, unless the parameter is invalid | The array above |
| `400` | `activity_type_id` is given with anything but digits, the empty string included | `{"error": "activity_type_id must be an integer"}` |

## POST /activities/sync

Imports the activities of the Garmin account that match an activity type. The activity types must be imported first: each activity is linked to the stored activity type whose `key` is its type key.

| Parameter | Required | Values |
| --- | --- | --- |
| `activityType` | yes | A Garmin activity type key, such as `running`; sent to Garmin as the `activityType` filter |
| `activitySubType` | no | A Garmin activity subtype key; sent to Garmin as the `activitySubType` filter when it is not empty |

The app asks Garmin for pages of 100 activities, from the first, until a page holds fewer than 100. An activity on two pages is recorded once, with its values from the first page. Nothing is written until every page is read and valid; then each activity is created, or updated when its `activity_id` is stored.

```bash
curl -X POST "http://localhost:3000/activities/sync?activityType=running"
```

```json
{"found": 42, "created": 40, "updated": 1}
```

| Field | Description |
| --- | --- |
| `found` | The number of distinct activities Garmin returned |
| `created` | How many of them were not stored and were created |
| `updated` | How many of them were stored and had at least one value changed; a stored activity with no change counts in neither `created` nor `updated` |

| Status | When | Body |
| --- | --- | --- |
| `200` | The activities were imported | `{"found": n, "created": n, "updated": n}` |
| `400` | `activityType` is missing or blank; no request is sent to Garmin | `{"error": "activityType is required"}` |
| `500` | `GARMIN_API_KEY` is missing or empty; no request is sent to Garmin | `{"error": "GARMIN_API_KEY is not set"}` |
| `500` | `GARMIN_API_KEY` holds a line break; no request is sent to Garmin | `{"error": "GARMIN_API_KEY is invalid"}` |
| `422` | Garmin answers `400` to a page, rejecting the `activityType` or `activitySubType` filter | `{"error": "Garmin rejected the activity type or subtype"}` |
| `422` | An activity has a type key that no stored activity type has | `{"error": "Activity type <key> is not recorded"}`, where `<key>` is that type key |
| `502` | An activity Garmin returns is not an object, has no integer `activityId`, has no `startTimeLocal` as `YYYY-MM-DD HH:MM:SS`, has a number, text or `isPR` field of another type, or has an `activityType` without an integer `typeId`, a non-empty string `typeKey` and an integer `parentTypeId` | `{"error": "Garmin activities response is invalid"}` |
| `502` | Garmin fails | One of the [Garmin failures](#garmin-failures) |

No activity is written when the endpoint answers anything but `200`.

## Garmin failures

Both sync endpoints answer `502` with one of these messages when Garmin fails:

| Message | When |
| --- | --- |
| `Garmin <resource> request failed: HTTP <status>` | The activity types or activities request answers a status other than `200`, or a body that is not a JSON array; `<resource>` is `activity types` or `activities`, and `<status>` is the status Garmin answered, such as `Garmin activities request failed: HTTP 500` |
| `Garmin authentication failed: invalid token` | The token request answers a token that is not a JWT with a future expiry |
| `Garmin authentication failed: HTTP <status>` | The token request answers a status other than 2xx, such as `Garmin authentication failed: HTTP 401` |
| `Garmin request failed: <Faraday error class>` | A request to Garmin times out or cannot connect, such as `Garmin request failed: Faraday::TimeoutError` or `Garmin request failed: Faraday::ConnectionFailed` |
