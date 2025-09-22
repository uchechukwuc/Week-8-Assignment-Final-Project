Notes & How to use

Save the SQL content in a file (e.g., luxedrive_schema.sql) and run it in your MySQL environment:

Using CLI: mysql -u user -p < luxedrive_schema.sql

Or paste into MySQL Workbench and execute.

This schema uses InnoDB (transactions, FK enforcement) and utf8mb4 encoding.

The script includes CHECK constraints (MySQL 8.0+ supports them).

Relationships demonstrated:

One-to-One: customers ↔ driver_license (customer_id PK in driver_license).

One-to-Many: customers → bookings, vehicles → maintenance, locations → vehicles.

Many-to-Many: vehicles ↔ features via vehicle_features; bookings ↔ addons via booking_addons.

A few sample rows are inserted so you can immediately query and test joins.

Add more constraints, triggers, stored procedures, or views if you need advanced functionality (e.g., automatic status update on booking confirmation).
