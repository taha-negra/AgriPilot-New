ALTER TABLE meteo
  ADD COLUMN IF NOT EXISTS pluie NUMERIC(10,2),
  ADD COLUMN IF NOT EXISTS direction_vent NUMERIC(10,2),
  ADD COLUMN IF NOT EXISTS code_meteo INT,
  ADD COLUMN IF NOT EXISTS payload JSONB;

CREATE TABLE IF NOT EXISTS meteo_prevision (
  id_prevision SERIAL PRIMARY KEY,
  id_exploitation INT REFERENCES exploitation(id_exploitation) ON DELETE CASCADE,
  latitude NUMERIC(10,6),
  longitude NUMERIC(10,6),
  date_prevision TIMESTAMP NOT NULL,
  temperature NUMERIC(10,2),
  humidite NUMERIC(10,2),
  probabilite_precipitation NUMERIC(10,2),
  precipitation NUMERIC(10,2),
  pluie NUMERIC(10,2),
  vitesse_vent NUMERIC(10,2),
  rafales_vent NUMERIC(10,2),
  code_meteo INT,
  source VARCHAR(100),
  payload JSONB,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  UNIQUE (id_exploitation, date_prevision)
);
