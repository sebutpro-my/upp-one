BEGIN;

CREATE EXTENSION IF NOT EXISTS pg_cron;

SELECT cron.schedule(
    'upp-one-expired-draft-cleanup',
    '0 * * * *',
    $cleanup$
        DELETE FROM private.form_drafts
        WHERE expires_at <= now();
    $cleanup$
);

COMMIT;
