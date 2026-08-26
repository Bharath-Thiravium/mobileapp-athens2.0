# Athens Enterprise Flutter

Android/Web-ready project workflow UI for Project Admin and Project User roles.

## Current prototype

- Role-aware login and navigation
- Project Admin projects, workflow configuration, and tasks panel
- Project User projects and assigned tasks panel
- Tenant-aware domain models and a repository boundary ready for REST integration
- Responsive Material 3 UI

Login uses the production Athens authentication endpoint at
`https://www.ai-athens.cloud/api/auth/login/`. Project Admin and Project User
credentials created in the web portal can sign in to the mobile app, including
users whose account onboarding is still in progress. Other platform roles are
rejected by the mobile role gate.

For another environment, override the API origin with
`--dart-define=ATHENS_API_BASE_URL=https://example.com`.

## Run

Flutter is not installed on the machine where these sources were generated. After installing Flutter:

```bash
flutter create --platforms=android,web .
flutter pub get
flutter run
```

### Flutter web local development

The production backend allows the fixed development origin
`http://localhost:5173`. Start Flutter on that port with:

```bash
dart run tool/run_web.dart
```

Or run Flutter directly:

```bash
flutter run -d chrome --web-port 5173
```

For a deployed web build, its frontend origin must be present in the backend's
CORS allowlist.

## Suggested backend boundary

All requests should carry the authenticated user token. Tenant-scoped endpoints should resolve `tenant_id` server-side from that token and validate project membership rather than trusting a tenant ID supplied by the client.

Core endpoints:

- `POST /api/v1/auth/login`
- `GET/POST /api/v1/companies`
- `GET/PATCH /api/v1/companies/{id}/subscription`
- `GET/PATCH /api/v1/companies/{id}/modules`
- `GET/POST /api/v1/projects`
- `GET/PUT /api/v1/projects/{id}/workflow`
- `GET/POST /api/v1/projects/{id}/members`
- `GET /api/v1/me/permissions`

## Access rules

1. Reject requests when the subscription is inactive, except billing and renewal routes.
2. Reject module routes when the company subscription does not include that module.
3. Resolve permissions using role + company + project membership + workflow-stage assignment.
4. Block execution when a required stage has no responsible company and surface a configuration alert to Project Admin.
