-- AgriPilot ne lit plus aucun capteur : la page Capteurs est une illustration.
-- Efface pour toujours les connexions enregistrees, leurs cles et leurs mesures.

DROP TABLE IF EXISTS iot_sensor_value;
DROP TABLE IF EXISTS iot_reading_type;
DROP TABLE IF EXISTS iot_sensor;
DROP TABLE IF EXISTS sensor_api_source;
