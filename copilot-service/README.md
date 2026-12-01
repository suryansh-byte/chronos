# CHRONOS Copilot service

The Flutter app calls this local Node service for Copilot replies. It binds only
to `127.0.0.1`; this is a development prototype, not a production or multi-user
service.

## Run

Use Node.js 22.12 or newer:

```powershell
cd copilot-service
npm install
npm start
```

The Copilot SDK must be authenticated with an eligible Copilot account. Use the
SDK's supported local GitHub sign-in, or set `COPILOT_GITHUB_TOKEN` in the
service process environment. Never put a token in Flutter code or commit it.

The service listens at `http://127.0.0.1:4317`. For Flutter Web, localhost is
also accepted. Android emulators use `10.0.2.2` to reach the host; this alias is
allowlisted while the service remains bound to loopback. Set
`CHRONOS_COPILOT_URL` with `--dart-define` when using a non-default host.

The service uses the SDK's empty mode and does not register filesystem or app
action tools. It has no authentication or tenant isolation and must not be
exposed to the network.
