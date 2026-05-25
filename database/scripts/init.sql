-- IoT Platform Database Initialization Script
-- PostgreSQL 15+

-- Create extensions
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "pg_trgm";

-- Devices table
CREATE TABLE IF NOT EXISTS devices (
    id SERIAL PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    device_type VARCHAR(100) NOT NULL,
    location VARCHAR(255),
    status VARCHAR(50) DEFAULT 'active',
    description VARCHAR(500),
    mac_address VARCHAR(17) UNIQUE,
    last_seen TIMESTAMP,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_devices_status ON devices(status);
CREATE INDEX idx_devices_type ON devices(device_type);
CREATE INDEX idx_devices_name ON devices USING gin(name gin_trgm_ops);
CREATE INDEX idx_devices_created ON devices(created_at);

-- Metrics table (time-series data)
CREATE TABLE IF NOT EXISTS metrics (
    id SERIAL PRIMARY KEY,
    device_id INTEGER NOT NULL REFERENCES devices(id) ON DELETE CASCADE,
    metric_type VARCHAR(100) NOT NULL,
    value FLOAT NOT NULL,
    unit VARCHAR(50),
    timestamp TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_metrics_device ON metrics(device_id);
CREATE INDEX idx_metrics_type ON metrics(metric_type);
CREATE INDEX idx_metrics_time ON metrics(timestamp DESC);
CREATE INDEX idx_metrics_device_time ON metrics(device_id, timestamp DESC);
CREATE INDEX idx_metrics_device_type_time ON metrics(device_id, metric_type, timestamp DESC);

-- Alerts table
CREATE TABLE IF NOT EXISTS alerts (
    id SERIAL PRIMARY KEY,
    device_id INTEGER NOT NULL REFERENCES devices(id) ON DELETE CASCADE,
    alert_type VARCHAR(100) NOT NULL,
    severity VARCHAR(50) DEFAULT 'info',
    message VARCHAR(500) NOT NULL,
    acknowledged BOOLEAN DEFAULT FALSE,
    acknowledged_at TIMESTAMP,
    acknowledged_by VARCHAR(255),
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_alerts_device ON alerts(device_id);
CREATE INDEX idx_alerts_severity ON alerts(severity);
CREATE INDEX idx_alerts_acknowledged ON alerts(acknowledged);
CREATE INDEX idx_alerts_created ON alerts(created_at DESC);

-- Audit logs table
CREATE TABLE IF NOT EXISTS audit_logs (
    id SERIAL PRIMARY KEY,
    action VARCHAR(255) NOT NULL,
    resource_type VARCHAR(100) NOT NULL,
    resource_id INTEGER,
    username VARCHAR(255),
    status VARCHAR(50),
    details VARCHAR(1000),
    timestamp TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_audit_timestamp ON audit_logs(timestamp DESC);
CREATE INDEX idx_audit_action ON audit_logs(action);
CREATE INDEX idx_audit_resource ON audit_logs(resource_type, resource_id);

-- Create trigger for updated_at
CREATE OR REPLACE FUNCTION update_updated_at_column()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ language 'plpgsql';

CREATE TRIGGER update_devices_updated_at BEFORE UPDATE
    ON devices FOR EACH ROW
    EXECUTE FUNCTION update_updated_at_column();

-- Create function for get device metrics
CREATE OR REPLACE FUNCTION get_device_metrics(
    p_device_id INTEGER,
    p_hours INTEGER DEFAULT 24
)
RETURNS TABLE (
    metric_type VARCHAR,
    count BIGINT,
    avg_value FLOAT,
    min_value FLOAT,
    max_value FLOAT
) AS $$
BEGIN
    RETURN QUERY
    SELECT
        m.metric_type,
        COUNT(*)::BIGINT,
        AVG(m.value)::FLOAT,
        MIN(m.value)::FLOAT,
        MAX(m.value)::FLOAT
    FROM metrics m
    WHERE m.device_id = p_device_id
        AND m.timestamp >= CURRENT_TIMESTAMP - (p_hours || ' hours')::INTERVAL
    GROUP BY m.metric_type;
END;
$$ LANGUAGE plpgsql;

-- Create function for get active alerts
CREATE OR REPLACE FUNCTION get_active_alerts(p_severity VARCHAR DEFAULT NULL)
RETURNS TABLE (
    id INTEGER,
    device_name VARCHAR,
    alert_type VARCHAR,
    severity VARCHAR,
    message VARCHAR,
    created_at TIMESTAMP
) AS $$
BEGIN
    RETURN QUERY
    SELECT
        a.id,
        d.name,
        a.alert_type,
        a.severity,
        a.message,
        a.created_at
    FROM alerts a
    JOIN devices d ON a.device_id = d.id
    WHERE a.acknowledged = FALSE
        AND (p_severity IS NULL OR a.severity = p_severity)
    ORDER BY a.created_at DESC;
END;
$$ LANGUAGE plpgsql;

-- Grant permissions
GRANT SELECT, INSERT, UPDATE ON devices TO postgres;
GRANT SELECT, INSERT ON metrics TO postgres;
GRANT SELECT, INSERT, UPDATE ON alerts TO postgres;
GRANT SELECT, INSERT ON audit_logs TO postgres;

-- Enable row-level security (optional)
ALTER TABLE devices ENABLE ROW LEVEL SECURITY;
ALTER TABLE metrics ENABLE ROW LEVEL SECURITY;
ALTER TABLE alerts ENABLE ROW LEVEL SECURITY;

-- Create roles for different access levels
CREATE ROLE api_user WITH LOGIN PASSWORD 'api_password';
GRANT SELECT, INSERT, UPDATE ON devices TO api_user;
GRANT SELECT, INSERT ON metrics TO api_user;
GRANT SELECT, INSERT, UPDATE ON alerts TO api_user;
GRANT SELECT, INSERT ON audit_logs TO api_user;

-- Set up table statistics autovacuum
ALTER TABLE metrics SET (autovacuum_vacuum_scale_factor = 0.01);
ALTER TABLE alerts SET (autovacuum_vacuum_scale_factor = 0.05);

-- Seed initial data (optional)
INSERT INTO devices (name, device_type, location, status, description) VALUES
    ('Sensor 1', 'temperature', 'Room A', 'active', 'Temperature sensor in room A'),
    ('Sensor 2', 'humidity', 'Room B', 'active', 'Humidity sensor in room B'),
    ('Sensor 3', 'light', 'Room C', 'active', 'Light sensor in room C')
ON CONFLICT DO NOTHING;

-- Create comments for documentation
COMMENT ON TABLE devices IS 'IoT devices connected to the platform';
COMMENT ON TABLE metrics IS 'Time-series metrics collected from devices';
COMMENT ON TABLE alerts IS 'Alerts and warnings generated from metrics';
COMMENT ON TABLE audit_logs IS 'Audit trail of API operations';
