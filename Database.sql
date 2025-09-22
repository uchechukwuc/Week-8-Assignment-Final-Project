-- luxedrive_schema.sql
-- Car Rental / LuxeDrive Database Schema
-- MySQL 8.0+ recommended

DROP DATABASE IF EXISTS luxedrive;
CREATE DATABASE luxedrive CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE luxedrive;

-- =====================================================
-- Reference: Simple, well-normalized schema for car rental
-- Tables include:
--   customers, driver_license (1:1)
--   locations
--   vehicle_types
--   vehicles
--   features, vehicle_features (M:N)
--   employees
--   maintenance (1:N vehicle -> maintenance)
--   bookings (customer + vehicle + location) (1:N)
--   booking_addons + addons (M:N-ish for add-on services)
--   payments / invoices
-- =====================================================

-- ---------- helper: strict mode enforcement ----------
SET sql_mode = 'STRICT_ALL_TABLES,NO_ENGINE_SUBSTITUTION';

-- -----------------------------
-- Customers (stores renter info)
-- -----------------------------
DROP TABLE IF EXISTS customers;
CREATE TABLE customers (
  customer_id INT AUTO_INCREMENT PRIMARY KEY,
  first_name VARCHAR(100) NOT NULL,
  last_name VARCHAR(100) NOT NULL,
  email VARCHAR(255) NOT NULL UNIQUE,
  phone VARCHAR(30),
  date_of_birth DATE,
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- ---------------------------------------
-- Driver license (one-to-one with customer)
-- ---------------------------------------
-- Use customer_id as PK to model 1:1 relationship
DROP TABLE IF EXISTS driver_license;
CREATE TABLE driver_license (
  customer_id INT PRIMARY KEY,  -- one-to-one with customers
  license_number VARCHAR(50) NOT NULL UNIQUE,
  issued_date DATE,
  expiry_date DATE,
  issuing_state VARCHAR(50),
  FOREIGN KEY (customer_id) REFERENCES customers(customer_id)
    ON DELETE CASCADE
    ON UPDATE CASCADE,
  CONSTRAINT chk_license_dates CHECK (expiry_date IS NULL OR issued_date <= expiry_date)
) ENGINE=InnoDB;

-- -----------------------------
-- Locations (branches / pickup)
-- -----------------------------
DROP TABLE IF EXISTS locations;
CREATE TABLE locations (
  location_id INT AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(150) NOT NULL,
  address TEXT,
  city VARCHAR(100),
  state VARCHAR(100),
  postal_code VARCHAR(20),
  phone VARCHAR(30),
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- -----------------------------
-- Vehicle types (Economy, SUV, etc.)
-- -----------------------------
DROP TABLE IF EXISTS vehicle_types;
CREATE TABLE vehicle_types (
  type_id INT AUTO_INCREMENT PRIMARY KEY,
  type_name VARCHAR(80) NOT NULL UNIQUE,
  description TEXT,
  base_daily_rate DECIMAL(10,2) NOT NULL DEFAULT 0.00
) ENGINE=InnoDB;

-- -----------------------------
-- Vehicles (fleet)
-- -----------------------------
DROP TABLE IF EXISTS vehicles;
CREATE TABLE vehicles (
  vehicle_id INT AUTO_INCREMENT PRIMARY KEY,
  vin VARCHAR(32) NOT NULL UNIQUE, -- vehicle identification number
  license_plate VARCHAR(20) NOT NULL UNIQUE,
  make VARCHAR(80) NOT NULL,
  model VARCHAR(80) NOT NULL,
  year YEAR,
  color VARCHAR(40),
  odometer_km INT DEFAULT 0,
  type_id INT NOT NULL,
  location_id INT, -- current branch
  is_available BOOLEAN NOT NULL DEFAULT TRUE,
  status ENUM('available','rented','maintenance','retired') NOT NULL DEFAULT 'available',
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  FOREIGN KEY (type_id) REFERENCES vehicle_types(type_id) ON DELETE RESTRICT ON UPDATE CASCADE,
  FOREIGN KEY (location_id) REFERENCES locations(location_id) ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB;

-- -----------------------------
-- Features (many-to-many with vehicles)
-- -----------------------------
DROP TABLE IF EXISTS features;
CREATE TABLE features (
  feature_id INT AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(100) NOT NULL UNIQUE,
  description TEXT
) ENGINE=InnoDB;

DROP TABLE IF EXISTS vehicle_features;
CREATE TABLE vehicle_features (
  vehicle_id INT NOT NULL,
  feature_id INT NOT NULL,
  PRIMARY KEY (vehicle_id, feature_id),
  FOREIGN KEY (vehicle_id) REFERENCES vehicles(vehicle_id) ON DELETE CASCADE ON UPDATE CASCADE,
  FOREIGN KEY (feature_id) REFERENCES features(feature_id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;


-- -----------------------------
-- Employees (staff)
-- -----------------------------
DROP TABLE IF EXISTS employees;
CREATE TABLE employees (
  employee_id INT AUTO_INCREMENT PRIMARY KEY,
  first_name VARCHAR(100) NOT NULL,
  last_name VARCHAR(100) NOT NULL,
  role VARCHAR(80),
  email VARCHAR(255) UNIQUE,
  phone VARCHAR(30),
  location_id INT,
  hire_date DATE,
  active BOOLEAN DEFAULT TRUE,
  FOREIGN KEY (location_id) REFERENCES locations(location_id) ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB;

-- -----------------------------
-- Maintenance records (1:N vehicle -> maintenance)
-- -----------------------------
DROP TABLE IF EXISTS maintenance;
CREATE TABLE maintenance (
  maintenance_id INT AUTO_INCREMENT PRIMARY KEY,
  vehicle_id INT NOT NULL,
  performed_by_employee_id INT,
  maintenance_date DATE NOT NULL,
  odometer_km INT,
  description TEXT,
  cost DECIMAL(10,2) DEFAULT 0.00,
  next_due_date DATE,
  FOREIGN KEY (vehicle_id) REFERENCES vehicles(vehicle_id) ON DELETE CASCADE ON UPDATE CASCADE,
  FOREIGN KEY (performed_by_employee_id) REFERENCES employees(employee_id) ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB;


-- -----------------------------
-- Addons (optional services: GPS, Child Seat, Insurance)
-- -----------------------------
DROP TABLE IF EXISTS addons;
CREATE TABLE addons (
  addon_id INT AUTO_INCREMENT PRIMARY KEY,
  name VARCHAR(120) NOT NULL UNIQUE,
  description TEXT,
  daily_price DECIMAL(8,2) DEFAULT 0.00
) ENGINE=InnoDB;

-- -----------------------------
-- Bookings
-- -----------------------------
DROP TABLE IF EXISTS bookings;
CREATE TABLE bookings (
  booking_id BIGINT AUTO_INCREMENT PRIMARY KEY,
  booking_ref VARCHAR(30) NOT NULL UNIQUE,
  customer_id INT NOT NULL,
  vehicle_id INT, -- assigned vehicle (nullable until assigned)
  pickup_location_id INT NOT NULL,
  return_location_id INT NOT NULL,
  pickup_datetime DATETIME NOT NULL,
  return_datetime DATETIME NOT NULL,
  daily_rate DECIMAL(10,2) NOT NULL,
  estimated_amount DECIMAL(12,2),
  status ENUM('reserved','confirmed','ongoing','completed','cancelled') NOT NULL DEFAULT 'reserved',
  created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  FOREIGN KEY (customer_id) REFERENCES customers(customer_id) ON DELETE RESTRICT ON UPDATE CASCADE,
  FOREIGN KEY (vehicle_id) REFERENCES vehicles(vehicle_id) ON DELETE SET NULL ON UPDATE CASCADE,
  FOREIGN KEY (pickup_location_id) REFERENCES locations(location_id) ON DELETE RESTRICT ON UPDATE CASCADE,
  FOREIGN KEY (return_location_id) REFERENCES locations(location_id) ON DELETE RESTRICT ON UPDATE CASCADE,
  CONSTRAINT chk_dates_booking CHECK (pickup_datetime < return_datetime)
) ENGINE=InnoDB;

-- -----------------------------
-- Booking_Addons (booking to addons many-to-many)
-- -----------------------------
DROP TABLE IF EXISTS booking_addons;
CREATE TABLE booking_addons (
  booking_id BIGINT NOT NULL,
  addon_id INT NOT NULL,
  quantity INT NOT NULL DEFAULT 1,
  price_per_unit DECIMAL(10,2) NOT NULL,
  PRIMARY KEY (booking_id, addon_id),
  FOREIGN KEY (booking_id) REFERENCES bookings(booking_id) ON DELETE CASCADE ON UPDATE CASCADE,
  FOREIGN KEY (addon_id) REFERENCES addons(addon_id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

-- -----------------------------
-- Payments / Invoices
-- -----------------------------
DROP TABLE IF EXISTS payments;
CREATE TABLE payments (
  payment_id BIGINT AUTO_INCREMENT PRIMARY KEY,
  booking_id BIGINT NOT NULL,
  payment_date DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  amount DECIMAL(12,2) NOT NULL,
  method ENUM('card','cash','bank_transfer','online') NOT NULL,
  transaction_ref VARCHAR(100),
  status ENUM('pending','completed','failed','refunded') NOT NULL DEFAULT 'pending',
  FOREIGN KEY (booking_id) REFERENCES bookings(booking_id) ON DELETE CASCADE ON UPDATE CASCADE
) ENGINE=InnoDB;

-- -----------------------------
-- Audit: vehicle_availability_history (example of history table)
-- -----------------------------
DROP TABLE IF EXISTS vehicle_availability_history;
CREATE TABLE vehicle_availability_history (
  history_id BIGINT AUTO_INCREMENT PRIMARY KEY,
  vehicle_id INT NOT NULL,
  prev_status ENUM('available','rented','maintenance','retired') NOT NULL,
  new_status ENUM('available','rented','maintenance','retired') NOT NULL,
  changed_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  changed_by_employee_id INT,
  FOREIGN KEY (vehicle_id) REFERENCES vehicles(vehicle_id) ON DELETE CASCADE ON UPDATE CASCADE,
  FOREIGN KEY (changed_by_employee_id) REFERENCES employees(employee_id) ON DELETE SET NULL ON UPDATE CASCADE
) ENGINE=InnoDB;

-- =====================================================
-- Sample data (small) to illustrate relationships
-- =====================================================
INSERT INTO locations (name, address, city, state, postal_code, phone)
VALUES
  ('Downtown Branch','123 Premium Drive', 'Cityville', 'LD', '12345', '+1234567001'),
  ('Airport Branch','Terminal 1, Airport Road', 'Cityville', 'LD', '12345', '+1234567002');

INSERT INTO vehicle_types (type_name, description, base_daily_rate)
VALUES
  ('Economy','Compact and fuel-efficient',29.00),
  ('Mid-Size SUV','Comfortable SUV',49.00),
  ('Luxury Sports','High performance luxury car',129.00),
  ('Family Van','Large van for families',69.00),
  ('Electric','Zero emission',79.00);

INSERT INTO vehicles (vin, license_plate, make, model, year, color, odometer_km, type_id, location_id, is_available, status)
VALUES
  ('1HGCM82633A004352','LD-1001','Toyota','Corolla',2019,'White',52000,1,1,TRUE,'available'),
  ('1FTFW1ET1EFA00001','LD-2001','Ford','Explorer',2020,'Black',32000,2,1,TRUE,'available'),
  ('JHMFA16586S000000','LD-3001','Porsche','911',2021,'Red',8000,3,1,TRUE,'available'),
  ('3C6UR5HL1JG000000','LD-4001','Mercedes','V-Class',2018,'Silver',64000,4,2,TRUE,'available'),
  ('5YJ3E1EA7JF000000','LD-5001','Tesla','Model 3',2022,'Blue',12000,5,2,TRUE,'available');

INSERT INTO customers (first_name, last_name, email, phone, date_of_birth)
VALUES
  ('John','Doe','john.doe@example.com','+1111111111','1990-05-10'),
  ('Jane','Smith','jane.smith@example.com','+1222222222','1985-11-25');

INSERT INTO driver_license (customer_id, license_number, issued_date, expiry_date, issuing_state)
VALUES
  (1,'D-12345678','2015-04-01','2026-04-01','LD'),
  (2,'D-87654321','2018-09-15','2029-09-15','LD');

INSERT INTO features (name, description) VALUES
  ('GPS','Inbuilt GPS navigation'),
  ('Child Seat','Child safety seat'),
  ('Bluetooth','Bluetooth audio connectivity'),
  ('Heated Seats','Front seats heating');

INSERT INTO vehicle_features (vehicle_id, feature_id) VALUES
  (1,1),(1,3), -- Corolla: GPS, Bluetooth
  (2,3),(2,4), -- Explorer: Bluetooth, Heated Seats
  (3,1),(3,4),(3,3), -- Porsche: GPS, Heated Seats, Bluetooth
  (5,1),(5,3); -- Tesla: GPS, Bluetooth

INSERT INTO employees (first_name, last_name, role, email, phone, location_id, hire_date)
VALUES
  ('Alice','Wong','Maintenance Manager','alice.wong@luxedrive.example','+1333000001',1,'2017-06-01'),
  ('Marcus','Brown','Branch Manager','marcus.brown@luxedrive.example','+1333000002',2,'2018-02-15');

INSERT INTO addons (name, description, daily_price) VALUES
  ('GPS Device','Portable GPS device',5.00),
  ('Child Seat','Baby/child seat',7.00),
  ('Full Insurance','Collision damage waiver',15.00);

-- Create a booking
INSERT INTO bookings (booking_ref, customer_id, vehicle_id, pickup_location_id, return_location_id, pickup_datetime, return_datetime, daily_rate, estimated_amount, status)
VALUES
  ('LR-0001', 1, 1, 1, 1, '2025-09-01 09:00:00', '2025-09-05 10:00:00', 29.00, 29.00*4, 'confirmed'),
  ('LR-0002', 2, NULL, 2, 1, '2025-10-10 12:00:00', '2025-10-12 12:00:00', 49.00, 49.00*2, 'reserved');

-- Addons for booking
INSERT INTO booking_addons (booking_id, addon_id, quantity, price_per_unit)
VALUES
  (1, 1, 1, 5.00), -- GPS
  (1, 3, 1, 15.00); -- Insurance

-- Payment for booking 1
INSERT INTO payments (booking_id, payment_date, amount, method, transaction_ref, status)
VALUES
  (1, NOW(), 29.00*4 + 5.00 + 15.00, 'card', 'TX-000100', 'completed');

-- Maintenance example
INSERT INTO maintenance (vehicle_id, performed_by_employee_id, maintenance_date, odometer_km, description, cost, next_due_date)
VALUES
  (2, 1, '2025-06-10', 32000, 'Brake pads replacement', 250.00, '2026-06-10');

-- Vehicle availability history entry
INSERT INTO vehicle_availability_history (vehicle_id, prev_status, new_status, changed_by_employee_id)
VALUES (1, 'available', 'rented', 2);

-- =====================================================
-- Index suggestions (create useful indexes for queries)
-- =====================================================
CREATE INDEX idx_vehicles_type ON vehicles(type_id);
CREATE INDEX idx_bookings_customer ON bookings(customer_id);
CREATE INDEX idx_bookings_vehicle ON bookings(vehicle_id);
CREATE INDEX idx_bookings_dates ON bookings(pickup_datetime, return_datetime);
CREATE INDEX idx_customers_email ON customers(email);

-- =====================================================
-- End of schema
-- =====================================================
