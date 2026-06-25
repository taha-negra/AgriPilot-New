BEGIN;

CREATE TABLE IF NOT EXISTS sensor_api_source (
  id SERIAL PRIMARY KEY,
  user_id INT REFERENCES exploitant(id_exploitant) ON DELETE SET NULL,
  exploitation_id INT NOT NULL REFERENCES exploitation(id_exploitation) ON DELETE CASCADE,
  source_name VARCHAR(180) NOT NULL,
  provider_name VARCHAR(120),
  base_url TEXT NOT NULL,
  farm_external_id VARCHAR(120),
  farm_param_name VARCHAR(80) DEFAULT 'farm_id',
  auth_type VARCHAR(40) DEFAULT 'api_key_header',
  auth_header_name VARCHAR(120) DEFAULT 'x-api-key',
  api_key_encrypted TEXT NOT NULL,
  latest_endpoint VARCHAR(220) DEFAULT '/latest',
  sensors_endpoint VARCHAR(220) DEFAULT '/sensors',
  readings_endpoint VARCHAR(220) DEFAULT '/readings',
  reading_values_endpoint VARCHAR(220) DEFAULT '/reading-values',
  parameter_names JSONB DEFAULT '["farm_id","sensor_id","reading_id","date_start","date_end"]'::jsonb,
  is_active BOOLEAN DEFAULT TRUE,
  last_test_status VARCHAR(40),
  last_test_message TEXT,
  last_test_at TIMESTAMP,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS iot_sensor (
  id SERIAL PRIMARY KEY,
  source_id INT NOT NULL REFERENCES sensor_api_source(id) ON DELETE CASCADE,
  external_sensor_id VARCHAR(160) NOT NULL,
  name VARCHAR(220),
  type VARCHAR(160),
  location TEXT,
  unit VARCHAR(40),
  status VARCHAR(60),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  UNIQUE (source_id, external_sensor_id)
);

CREATE TABLE IF NOT EXISTS iot_reading_type (
  id SERIAL PRIMARY KEY,
  source_id INT NOT NULL REFERENCES sensor_api_source(id) ON DELETE CASCADE,
  sensor_id INT REFERENCES iot_sensor(id) ON DELETE CASCADE,
  external_reading_id VARCHAR(160),
  label VARCHAR(220),
  type VARCHAR(160),
  unit VARCHAR(40),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  UNIQUE (source_id, sensor_id, external_reading_id, label, type)
);

CREATE TABLE IF NOT EXISTS iot_sensor_value (
  id SERIAL PRIMARY KEY,
  sensor_id INT NOT NULL REFERENCES iot_sensor(id) ON DELETE CASCADE,
  reading_type VARCHAR(220),
  value NUMERIC(18,6),
  unit VARCHAR(40),
  measured_at TIMESTAMP,
  synced_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  UNIQUE (sensor_id, reading_type, measured_at)
);

CREATE INDEX IF NOT EXISTS idx_sensor_api_source_exploitation
  ON sensor_api_source(exploitation_id);
CREATE INDEX IF NOT EXISTS idx_iot_sensor_source
  ON iot_sensor(source_id);
CREATE INDEX IF NOT EXISTS idx_iot_sensor_value_sensor
  ON iot_sensor_value(sensor_id, measured_at DESC);

COMMIT;
