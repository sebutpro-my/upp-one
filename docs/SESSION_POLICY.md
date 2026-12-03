# UPP ONE — Session Management Policy

## 1. Document Information

- Project: UPP ONE
- Organisation: Unit Pembangunan dan Penyelenggaraan, JAINJ
- Version: 1.0
- Date: 4 December 2026
- Development Module: 1.4E
- Reference: Master Roadmap V2.0
- Status: Internal Development Policy

## 2. Purpose

This document defines the session management policy
for UPP ONE, an internal administrative system
for authorised UPP JAINJ personnel.

The policy governs user authentication sessions,
inactivity monitoring, session recovery,
token handling and automatic logout.

## 3. Approved Session Policy

| Setting | Value |
| --- | --- |
| Inactivity timeout | 30 minutes |
| Warning period | 5 minutes |
| Warning starts after | 25 minutes |
| Remember Me | Not provided |
| Access token lifetime | 3600 seconds |
| Token refresh | Managed by Supabase SDK |
| Sign-out scope | Current session |
| Public registration | Disabled |
| Anonymous access | Disabled |

The inactivity timeout and warning period
are application-level policies.

## 4. Session Management Principles

- Supabase Auth is the authentication provider.
- The application must monitor authentication
  state changes.
- Authentication success alone does not grant
  unrestricted access to protected data.
- Session identity and expiry must be checked.
- Invalid or unverifiable sessions must not
  grant access to protected application pages.
- Passwords must not be stored by the application.
- Tokens must not be duplicated into custom
  application storage or exposed through logs.
- Session persistence managed by the Supabase
  SDK may be retained, subject to this policy.

## 5. Proposed Session States

### checking

The application is checking the current session.

Protected content must remain inaccessible.

### unauthenticated

No valid authenticated session is available.

The application displays LoginPage.

### active

The current local session satisfies the
application session checks.

Protected content may be displayed subject
to the applicable authorisation rules.

### warning

The inactivity warning threshold has been reached.

The application displays a session warning
and allows explicit session continuation.

### ending

Session termination is in progress.

Protected content must be inaccessible.

### unavailable

The current session cannot be verified
or its termination cannot be confirmed.

Protected content must be inaccessible.

The application may provide a safe retry
or session recovery action.

## 6. Inactivity Monitoring

The inactivity timeout is 30 minutes.

The warning threshold is 25 minutes.

The warning period is 5 minutes.

Recognised user activities may include:

- Pointer interaction.
- Touch interaction.
- Keyboard interaction.
- Form editing.
- User-initiated scrolling.
- Explicit session continuation.

Passive events must not reset inactivity:

- Automatic token refresh.
- Automatic API requests.
- Background tasks.
- Application rebuilds.
- Automatic screen updates.
- Browser refresh without user interaction
  with protected application content.

Inactivity must be calculated using the
last recorded activity timestamp.

The countdown must not depend solely
on periodic timer execution.

## 7. Inactivity Warning

At 25 minutes of inactivity, the application
should display an inactivity warning.

The warning should show the remaining time
before automatic logout.

Available actions:

- Continue Session.
- Log Out.

Continue Session requires the current session
to pass the applicable session checks.

Successful continuation resets the
inactivity timestamp.

Once the warning is displayed, explicit
confirmation is required to continue.

An expired inactivity deadline must not
be extended by a late user interaction.

## 8. Automatic Logout

At 30 minutes of inactivity:

1. Block access to protected content.
2. Initiate current-session termination.
3. Verify the absence of the local session.
4. Clear application session activity records
   after confirmed session termination.
5. Return the user to LoginPage.
6. Display an appropriate termination message.

If session termination fails, protected
content must remain inaccessible.

A safe session recovery action must be
available where appropriate.

An unresolved automatic logout must not
be bypassed by refreshing the application.

## 9. Browser Refresh and Background Behaviour

The application should retain sufficient
non-secret session activity information
to enforce inactivity rules after refresh.

Activity information must be associated
with the applicable authenticated session.

On application startup or resume:

- Check the current session.
- Check the inactivity deadline.
- Restore an eligible active session.
- Block expired or unverifiable sessions.
- Do not reset inactivity merely because
  the browser was refreshed.

Background timer throttling must not
extend the inactivity deadline.

If the browser is suspended, enforce
the deadline before protected content
becomes accessible again.

Multiple-tab behaviour must be considered
during implementation and testing.

## 10. Token Management

Access token lifetime is configured as
3600 seconds in the current Supabase setup.

Token refresh should be managed by
the Supabase SDK.

A refreshed token must not automatically
reset the inactivity deadline.

The application must respond appropriately
to session expiry, token refresh events,
sign-in events and sign-out events.

The application must not assume that an
expired or unavailable local session
is authorised to access protected content.

## 11. Network Interruption

Network failure must be distinguished
from confirmed session termination.

If a session cannot be verified,
protected content must remain inaccessible
until the applicable checks succeed.

The application may provide a safe retry
or session recovery mechanism.

Network failure must not reset inactivity
or bypass a pending automatic logout.

## 12. Session Termination Reasons

The implementation should distinguish:

- Manual logout.
- Inactivity timeout.
- Session expiry.
- Authentication state change.
- Invalid session.
- Unavailable session verification.

User-facing messages must not expose
sensitive technical information.

## 13. Remember Me

Remember Me is not provided.

The application must not implement custom
password storage or saved credential storage.

This does not disable normal session
persistence managed by the Supabase SDK.

Persisted sessions remain subject to
the application inactivity policy.

## 14. Security Boundaries

Application-level inactivity monitoring
is not a server-enforced security boundary.

Client-side timestamps and application
behaviour may be modified or bypassed.

Current-session logout does not guarantee
immediate revocation of every access token
that has already been issued.

Protected data must be secured through:

- Server-side authentication.
- Appropriate authorisation.
- Row Level Security.
- Least-privilege access policies.
- Secure database and API design.

Secret keys and service-role keys must
never be included in the Flutter Web client.

## 15. Supabase Plan Considerations

UPP ONE currently targets the free plan
to minimise development expenditure.

The application must not depend on
paid server-side inactivity timeout,
time-boxed session or single-session features.

Plan capabilities should be reviewed
before official production deployment.

The application-level inactivity policy
must not be represented as equivalent
to server-enforced inactivity restrictions.

## 16. Development and Testing

The implementation must include tests for:

- Initial session validation.
- Authentication state changes.
- Valid and invalid session handling.
- Token refresh behaviour.
- Session expiry.
- Inactivity threshold calculation.
- Warning threshold calculation.
- Explicit session continuation.
- Automatic logout.
- Browser refresh.
- Background and resume behaviour.
- Network interruption.
- Session termination failure.
- Lifecycle and subscription disposal.
- Existing authentication regression tests.

Automated tests should use simulated clocks
and simulated session providers where practical.

Real authentication tests must use
the dedicated development test account.

## 17. Deployment Restrictions

UPP ONE remains an internal development project.

No official or sensitive department data
may be introduced until the required
security controls and approvals are completed.

Successful authentication testing does not
constitute production security approval.

## 18. Development Baseline

- Module 1.4D: Completed.
- Automated tests: 814 passed.
- Last reported GitHub workflow: Green.
- Real Supabase authentication: Passed.
- Session persistence after refresh: Passed.
- Current-session termination: Passed.
- Authentication failure handling: Passed.
- Server log audit: Accepted with limitations.

## 19. Policy Change Control

Changes to inactivity duration, warning period,
session persistence or access restrictions
must be reviewed before implementation.

This document records the development policy.
It does not constitute formal departmental
ICT or security approval.
