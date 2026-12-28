# Candidate and Recruiter User Guide

## Candidates

1. Create an account with a name, email, and password. Public signup starts with candidate access.
2. Confirm the email if Supabase email confirmation is enabled for the project.
3. Sign in and open the Candidate Dashboard to update the profile name and review application history.
4. Browse `/careers`, open a job, and submit one application. The database unique constraint is intended to prevent duplicates.
5. Withdraw an eligible application from the dashboard when the withdrawal proposal is installed.
6. Use the password recovery link from the login screen to request a reset, then set a new password through the emailed link.
7. Request recruiter access from the Candidate Dashboard. An authorized Admin must approve it.

## Recruiters

After an Admin approves recruiter access, sign in and use `/recruiter` to review applications for owned jobs. Use `/jobs` to create and edit listings, publish or draft them, close a listing with confirmation, and reopen a closed listing. Application review options follow the allowed transition rules.

## Limits

These workflows are implemented in the repository but require a correctly configured and migrated Supabase project. Hosted email, database, and role workflows have not been verified. The initial-admin setup is an owner-controlled staging/operations task, not a signup option.
