-- ============================================================
-- Smart Traffic Management System — Database Schema
-- Engine: MySQL / PostgreSQL compatible (minor type tweaks noted)
-- ============================================================

CREATE DATABASE IF NOT EXISTS traffic_management;
USE traffic_management;

-- ------------------------------------------------------------
-- USERS — admins and operators who can log in and control signals
-- ------------------------------------------------------------
CREATE TABLE users (
    user_id         INT AUTO_INCREMENT PRIMARY KEY,
    username        VARCHAR(50)  NOT NULL UNIQUE,
    password_hash   VARCHAR(255) NOT NULL,        -- store a bcrypt/argon2 hash, never plain text
    full_name       VARCHAR(100) NOT NULL,
    role            ENUM('admin', 'operator', 'viewer') NOT NULL DEFAULT 'operator',
    email           VARCHAR(120) UNIQUE,
    is_active       BOOLEAN DEFAULT TRUE,
    last_login_at   DATETIME NULL,
    created_at      DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- ------------------------------------------------------------
-- SIGNALS — every traffic light / intersection controller in the network
-- ------------------------------------------------------------
CREATE TABLE signals (
    signal_id       INT AUTO_INCREMENT PRIMARY KEY,
    intersection    VARCHAR(120) NOT NULL,          -- e.g. "5th Ave & Main St"
    zone            VARCHAR(80)  NOT NULL,           -- district / region grouping
    latitude        DECIMAL(9,6),
    longitude       DECIMAL(9,6),
    current_state   ENUM('red', 'amber', 'green') NOT NULL DEFAULT 'red',
    control_mode    ENUM('auto', 'manual') NOT NULL DEFAULT 'auto',
    cycle_red_secs  INT NOT NULL DEFAULT 30,
    cycle_amber_secs INT NOT NULL DEFAULT 5,
    cycle_green_secs INT NOT NULL DEFAULT 25,
    status          ENUM('online', 'offline', 'maintenance') NOT NULL DEFAULT 'online',
    last_changed_by INT NULL,                        -- references users.user_id when manually overridden
    last_changed_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    created_at      DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (last_changed_by) REFERENCES users(user_id) ON DELETE SET NULL
);

-- ------------------------------------------------------------
-- RECORDS — time-series log of vehicle counts / sensor readings per signal
-- ------------------------------------------------------------
CREATE TABLE records (
    record_id       BIGINT AUTO_INCREMENT PRIMARY KEY,
    signal_id       INT NOT NULL,
    recorded_at     DATETIME DEFAULT CURRENT_TIMESTAMP,
    vehicle_count   INT NOT NULL DEFAULT 0,           -- vehicles detected in the interval
    avg_speed_kmh   DECIMAL(5,2) NULL,
    congestion_level ENUM('low', 'moderate', 'high', 'severe') NOT NULL DEFAULT 'low',
    signal_state_at_time ENUM('red', 'amber', 'green') NOT NULL,
    FOREIGN KEY (signal_id) REFERENCES signals(signal_id) ON DELETE CASCADE,
    INDEX idx_records_signal_time (signal_id, recorded_at)
);

-- ------------------------------------------------------------
-- INCIDENTS — accidents, breakdowns, hazards, signal faults, etc.
-- ------------------------------------------------------------
CREATE TABLE incidents (
    incident_id     INT AUTO_INCREMENT PRIMARY KEY,
    signal_id       INT NULL,                         -- nullable: incident may not be at a signal
    incident_type   ENUM('accident', 'breakdown', 'hazard', 'signal_fault', 'congestion', 'other') NOT NULL,
    severity        ENUM('low', 'medium', 'high', 'critical') NOT NULL DEFAULT 'medium',
    location_desc   VARCHAR(200) NOT NULL,
    description     TEXT,
    status          ENUM('reported', 'acknowledged', 'in_progress', 'resolved') NOT NULL DEFAULT 'reported',
    reported_by     INT NULL,                          -- references users.user_id
    reported_at     DATETIME DEFAULT CURRENT_TIMESTAMP,
    resolved_at     DATETIME NULL,
    FOREIGN KEY (signal_id) REFERENCES signals(signal_id) ON DELETE SET NULL,
    FOREIGN KEY (reported_by) REFERENCES users(user_id) ON DELETE SET NULL,
    INDEX idx_incidents_status (status),
    INDEX idx_incidents_reported_at (reported_at)
);

-- ------------------------------------------------------------
-- Seed data (demo)
-- ------------------------------------------------------------
INSERT INTO users (username, password_hash, full_name, role, email) VALUES
('admin', '$2b$12$replace_with_real_hash', 'System Administrator', 'admin', 'admin@trafficcontrol.gov'),
('operator1', '$2b$12$replace_with_real_hash', 'Asha Mire', 'operator', 'asha@trafficcontrol.gov');

INSERT INTO signals (intersection, zone, latitude, longitude, current_state, control_mode) VALUES
('5th Ave & Main St', 'Downtown', 9.560000, 44.065000, 'green', 'auto'),
('Airport Rd & 26 June St', 'East Zone', 9.558000, 44.080000, 'red', 'auto'),
('National Hwy & Sha-Calaamad', 'North Zone', 9.570000, 44.060000, 'amber', 'manual');

-- Example analytical query: average vehicle count by intersection over the last 24h
-- SELECT s.intersection, AVG(r.vehicle_count) AS avg_vehicles
-- FROM records r
-- JOIN signals s ON s.signal_id = r.signal_id
-- WHERE r.recorded_at >= NOW() - INTERVAL 1 DAY
-- GROUP BY s.intersection
-- ORDER BY avg_vehicles DESC;
