# UPP ONE V1.0 — operational release controls

Baseline deployed UI: 7479efb5d493923e825c617f5997445b62dd9604.
The corresponding Production backend changes were previously reconciled and
verified with the outgoing-workflow and upload gates closed.

- `UPP_ONE_CORRESPONDENCE_RELEASE`: false by default; enables the five client
  release switches together. Does not confer server permissions.
- `UPP_ONE_CORRESPONDENCE_SIMULATION`: false by default, development only.
  Even if requested, it cannot enable simulation in an operational build.
- Production builds must explicitly set simulation to false. Recovery may
  restore authorized live navigation only, never simulated registration or data.
- Database RLS, session, identity, RBAC, storage authorization and transaction
  recovery are unchanged. Existing closed-gate regression tests are retained.
- Full test suite uses default closed flags; focused release-profile tests are
  also run with operational and development flags. All RPC fixtures are offline.
- The deployment workflow remains manually approved on main and includes the
  explicit enable_operations input. Check deployed metadata before acceptance.
- Backend outgoing workflow and upload gates are separate operator-controlled
  settings. Enable only following successful validation and explicit approval.
  Do not copy keys, service-role credentials, or staging data into Production.
- If rollback is necessary, close backend gates and redeploy the main workflow
  with enable_operations unchecked. Do not assume this rolls back data or
  blocks independently authorized direct RPC writes.
