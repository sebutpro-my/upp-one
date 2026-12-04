# UPP ONE

## Module 1.4G — Password Recovery

Completion Date: 5 December 2026
Status: Completed within current development scope
Release Stage: Early Release Development

## 1. Objective

Provide a functional and controlled password
recovery process for UPP ONE internal users
through Supabase Authentication.

## 2. Completed Components

- Password Policy
- Password Recovery Result
- Password Recovery Service
- Password Recovery Controller
- Forgot Password Page
- Reset Password Page
- Password Reset Controller
- Recovery Session Guard
- Recovery Restriction Storage
- Recovery Session Service
- Recovery Session Page
- Recovery Link Parser
- Recovery URL Cleanup
- LoginPage Integration
- AppStartupPage Integration
- Supabase Authentication Integration
- Gmail SMTP Configuration
- Official Password Recovery Email Template

## 3. Password Policy

The application validates the following:

- Minimum 12 characters
- Uppercase character
- Lowercase character
- Number
- Special character
- Matching password confirmation

Server-side password policy enforcement
remains subject to security review.

## 4. Recovery Flow

1. User requests password recovery.
2. Supabase processes the request.
3. Recovery email is delivered via Gmail SMTP.
4. User opens the recovery link.
5. Recovery access restrictions are applied.
6. Supabase verifies the recovery token.
7. User sets a new password.
8. Recovery session termination is confirmed.
9. User returns to the login page.
10. User signs in using the new password.

## 5. Verified Security Behaviour

- Invalid recovery links are rejected.
- Used recovery tokens are rejected.
- Recovery sessions are restricted from
  normal application navigation.
- Recovery URL parameters are removed.
- Password confirmation is validated.
- Recovery restrictions persist after refresh.
- Refresh does not automatically restore
  password update authorization.
- Successful password updates require
  recovery session termination.
- Previous password is rejected after update.
- New password is accepted.
- Temporary backgrounding and returning
  through the iOS App Switcher were tested
  successfully.

## 6. Automated Test Results

Previous baseline: 937 tests

Additional tests:

- G-A: 12
- G-B: 18
- G-C: 10
- G-D1: 12
- G-D2B-1: 16
- G-D3A: 12
- G-D3B: 8
- G-D3C: 8

Total additional tests: 96
Latest confirmed baseline: 1033

All tests passed as reported during development.
Latest functional deployment workflow: Passed.

## 7. Live Verification

- Gmail SMTP configuration: Passed
- Official email template: Passed
- Actual recovery email delivery: Passed
- Actual recovery token verification: Passed
- Actual password update: Passed
- Login using new password: Passed
- Login using previous password: Rejected
- Used recovery token: Rejected
- Recovery session refresh: Restricted
- G-E1 verification: 12/12
- G-E2 verification: 28/28

## 8. Known Limitations

The module has been verified within a controlled
development environment using a test account.

The following items remain subject to review
before internal pilot or official deployment:

- Cross-tab recovery session synchronization.
- Server-side authorization and RLS policies.
- Server-side password policy enforcement.
- Revocation of sessions on other devices.
- Actual expired-token verification.
- SMTP delivery limits and reliability.
- Recovery operation rate limiting.
- Browser storage failure and concurrency.
- Security review of recovery credentials.
- Departmental approval of email infrastructure.
- Exposure of tokens in third-party logs.

An intermittent recovery restriction issue
was reported after leaving the browser.

A controlled test using the iOS App Switcher
passed. The original root cause was not
conclusively identified and remains recorded
for further investigation if reproduced.

Client-side restrictions are not a substitute
for server-side access control.

## 9. Development Cost

Additional reported development cost: RM0

Current email infrastructure uses Gmail SMTP
for controlled development testing.

## 10. Completion Status

Module 1.4G is completed within the verified
development scope, subject to final closure
confirmation.

This document does not constitute production
security certification or official approval.

## 11. Next Module

Module 1.4H — Access Control

UPP ONE Master Roadmap V2.0
Early Release Roadmap V1.0
