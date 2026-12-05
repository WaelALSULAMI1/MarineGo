-- Cache of normalised weather forecasts for the trip weather assessment (Issue #10).
-- One row per forecast location, replaced when the backend downloads a newer forecast. Holds provider data only:
-- no user, booking or passenger information. No existing table or value is changed.

CREATE TABLE weather_forecasts (
    location_key text PRIMARY KEY
        CONSTRAINT weather_forecasts_location_key_format CHECK (location_key ~ '^[a-z0-9_]{1,60}$'),
    retrieved_at timestamptz NOT NULL,
    last_hour timestamptz NOT NULL,
    forecast jsonb NOT NULL
        CONSTRAINT weather_forecasts_forecast_is_object CHECK (jsonb_typeof(forecast) = 'object')
);

COMMENT ON TABLE weather_forecasts IS
    'Cache-aside copy of provider forecasts, refreshed on demand after a three-hour TTL. Not observed weather.';
COMMENT ON COLUMN weather_forecasts.retrieved_at IS
    'When the backend downloaded the forecast, not when the provider''s model was run.';
COMMENT ON COLUMN weather_forecasts.last_hour IS 'Last forecast hour (UTC); rows a day past it are deleted.';
