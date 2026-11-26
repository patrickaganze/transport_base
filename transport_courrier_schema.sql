-- ============================================================
--  BASE DE DONNÉES : transport_courrier
--  Transport de passagers, colis et courriers - multi-agences
--  MySQL 8+ / InnoDB / utf8mb4
--
--  NOTE : les tables de Spatie Laravel Permission (roles, permissions,
--  model_has_roles, model_has_permissions, role_has_permissions)
--  et de Sanctum (personal_access_tokens) seront créées par les
--  migrations officielles des packages. Elles ne sont pas répétées ici.
-- ============================================================

CREATE DATABASE IF NOT EXISTS transport_courrier
  CHARACTER SET utf8mb4
  COLLATE utf8mb4_unicode_ci;

USE transport_courrier;

SET FOREIGN_KEY_CHECKS = 0;

-- ------------------------------------------------------------
-- 1. AGENCES
-- ------------------------------------------------------------
CREATE TABLE agencies (
  id            BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  code          VARCHAR(20)  NOT NULL,                -- AG001
  name          VARCHAR(150) NOT NULL,
  city          VARCHAR(100) NOT NULL,
  address       VARCHAR(255) NULL,
  phone         VARCHAR(30)  NULL,
  email         VARCHAR(150) NULL,
  manager_id    BIGINT UNSIGNED NULL,                 -- responsable (FK ajoutée plus bas)
  is_active     TINYINT(1)   NOT NULL DEFAULT 1,
  created_at    TIMESTAMP NULL,
  updated_at    TIMESTAMP NULL,
  deleted_at    TIMESTAMP NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_agencies_code (code),
  KEY idx_agencies_city (city),
  KEY idx_agencies_active (is_active)
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- 2. UTILISATEURS (employés)
-- ------------------------------------------------------------
CREATE TABLE users (
  id             BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  agency_id      BIGINT UNSIGNED NULL,                -- NULL = accès global (super admin)
  name           VARCHAR(150) NOT NULL,
  email          VARCHAR(150) NOT NULL,
  phone          VARCHAR(30)  NULL,
  password       VARCHAR(255) NOT NULL,
  is_active      TINYINT(1)   NOT NULL DEFAULT 1,
  last_login_at  TIMESTAMP NULL,
  email_verified_at TIMESTAMP NULL,
  remember_token VARCHAR(100) NULL,
  created_at     TIMESTAMP NULL,
  updated_at     TIMESTAMP NULL,
  deleted_at     TIMESTAMP NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_users_email (email),
  KEY idx_users_agency (agency_id),
  CONSTRAINT fk_users_agency FOREIGN KEY (agency_id) REFERENCES agencies(id) ON DELETE SET NULL
) ENGINE=InnoDB;

ALTER TABLE agencies
  ADD CONSTRAINT fk_agencies_manager FOREIGN KEY (manager_id) REFERENCES users(id) ON DELETE SET NULL;

-- ------------------------------------------------------------
-- 3. GUICHETS
-- ------------------------------------------------------------
CREATE TABLE counters (
  id          BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  agency_id   BIGINT UNSIGNED NOT NULL,
  number      SMALLINT UNSIGNED NOT NULL,              -- Guichet 1, 2, 3...
  name        VARCHAR(100) NOT NULL,
  activity    ENUM('tickets','parcels','both') NOT NULL DEFAULT 'both',
  is_active   TINYINT(1) NOT NULL DEFAULT 1,
  created_at  TIMESTAMP NULL,
  updated_at  TIMESTAMP NULL,
  deleted_at  TIMESTAMP NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_counters_agency_number (agency_id, number),
  CONSTRAINT fk_counters_agency FOREIGN KEY (agency_id) REFERENCES agencies(id) ON DELETE CASCADE
) ENGINE=InnoDB;

-- Employés autorisés sur un guichet
CREATE TABLE counter_user (
  counter_id  BIGINT UNSIGNED NOT NULL,
  user_id     BIGINT UNSIGNED NOT NULL,
  created_at  TIMESTAMP NULL,
  updated_at  TIMESTAMP NULL,
  PRIMARY KEY (counter_id, user_id),
  CONSTRAINT fk_cu_counter FOREIGN KEY (counter_id) REFERENCES counters(id) ON DELETE CASCADE,
  CONSTRAINT fk_cu_user    FOREIGN KEY (user_id)    REFERENCES users(id)    ON DELETE CASCADE
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- 4. DESTINATIONS, CLIENTS, VÉHICULES
-- ------------------------------------------------------------
CREATE TABLE destinations (
  id          BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  name        VARCHAR(120) NOT NULL,
  city        VARCHAR(100) NOT NULL,
  country     VARCHAR(100) NOT NULL DEFAULT 'Burundi',
  agency_id   BIGINT UNSIGNED NULL,                    -- agence desservant cette destination
  is_active   TINYINT(1) NOT NULL DEFAULT 1,
  created_at  TIMESTAMP NULL,
  updated_at  TIMESTAMP NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_destinations_name_city (name, city),
  CONSTRAINT fk_destinations_agency FOREIGN KEY (agency_id) REFERENCES agencies(id) ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE customers (
  id          BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  full_name   VARCHAR(150) NOT NULL,
  phone       VARCHAR(30)  NULL,
  email       VARCHAR(150) NULL,
  address     VARCHAR(255) NULL,
  id_document VARCHAR(60)  NULL,                       -- CNI / passeport
  created_at  TIMESTAMP NULL,
  updated_at  TIMESTAMP NULL,
  deleted_at  TIMESTAMP NULL,
  PRIMARY KEY (id),
  KEY idx_customers_phone (phone),
  KEY idx_customers_name (full_name)
) ENGINE=InnoDB;

CREATE TABLE vehicles (
  id            BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  code          VARCHAR(30) NOT NULL,                  -- BUS-02
  plate_number  VARCHAR(30) NOT NULL,
  type          ENUM('bus','minibus','truck','van','other') NOT NULL DEFAULT 'bus',
  seats         SMALLINT UNSIGNED NOT NULL DEFAULT 0,
  agency_id     BIGINT UNSIGNED NULL,                  -- agence de rattachement
  status        ENUM('available','in_service','maintenance','inactive') NOT NULL DEFAULT 'available',
  created_at    TIMESTAMP NULL,
  updated_at    TIMESTAMP NULL,
  deleted_at    TIMESTAMP NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_vehicles_code (code),
  UNIQUE KEY uq_vehicles_plate (plate_number),
  CONSTRAINT fk_vehicles_agency FOREIGN KEY (agency_id) REFERENCES agencies(id) ON DELETE SET NULL
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- 5. ITINÉRAIRES, TARIFS, VOYAGES
-- ------------------------------------------------------------
CREATE TABLE routes (
  id                 BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  origin_agency_id   BIGINT UNSIGNED NOT NULL,
  destination_agency_id BIGINT UNSIGNED NOT NULL,
  distance_km        DECIMAL(8,2) NULL,
  duration_minutes   INT UNSIGNED NULL,
  is_active          TINYINT(1) NOT NULL DEFAULT 1,
  created_at         TIMESTAMP NULL,
  updated_at         TIMESTAMP NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_routes_pair (origin_agency_id, destination_agency_id),
  CONSTRAINT fk_routes_origin FOREIGN KEY (origin_agency_id)      REFERENCES agencies(id),
  CONSTRAINT fk_routes_dest   FOREIGN KEY (destination_agency_id) REFERENCES agencies(id)
) ENGINE=InnoDB;

CREATE TABLE tariffs (
  id             BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  route_id       BIGINT UNSIGNED NOT NULL,
  type           ENUM('ticket','parcel') NOT NULL,
  parcel_type    ENUM('envelope','small','medium','large','heavy','other') NULL,  -- NULL pour ticket
  base_price     DECIMAL(14,2) NOT NULL DEFAULT 0,
  price_per_kg   DECIMAL(14,2) NOT NULL DEFAULT 0,
  valid_from     DATE NULL,
  valid_to       DATE NULL,
  is_active      TINYINT(1) NOT NULL DEFAULT 1,
  created_by     BIGINT UNSIGNED NULL,
  created_at     TIMESTAMP NULL,
  updated_at     TIMESTAMP NULL,
  PRIMARY KEY (id),
  KEY idx_tariffs_lookup (route_id, type, parcel_type, is_active),
  CONSTRAINT fk_tariffs_route FOREIGN KEY (route_id)   REFERENCES routes(id) ON DELETE CASCADE,
  CONSTRAINT fk_tariffs_user  FOREIGN KEY (created_by) REFERENCES users(id)  ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE trips (
  id             BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  route_id       BIGINT UNSIGNED NOT NULL,
  vehicle_id     BIGINT UNSIGNED NOT NULL,
  driver_id      BIGINT UNSIGNED NULL,                 -- users.id (chauffeur)
  departure_at   DATETIME NOT NULL,
  arrival_at     DATETIME NULL,
  status         ENUM('scheduled','boarding','departed','arrived','cancelled') NOT NULL DEFAULT 'scheduled',
  seats_total    SMALLINT UNSIGNED NOT NULL DEFAULT 0,
  created_by     BIGINT UNSIGNED NULL,
  created_at     TIMESTAMP NULL,
  updated_at     TIMESTAMP NULL,
  PRIMARY KEY (id),
  KEY idx_trips_departure (departure_at),
  KEY idx_trips_status (status),
  CONSTRAINT fk_trips_route   FOREIGN KEY (route_id)   REFERENCES routes(id),
  CONSTRAINT fk_trips_vehicle FOREIGN KEY (vehicle_id) REFERENCES vehicles(id),
  CONSTRAINT fk_trips_driver  FOREIGN KEY (driver_id)  REFERENCES users(id)  ON DELETE SET NULL,
  CONSTRAINT fk_trips_creator FOREIGN KEY (created_by) REFERENCES users(id)  ON DELETE SET NULL
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- 6. PAIEMENTS ET CAISSE
-- ------------------------------------------------------------
CREATE TABLE payment_methods (
  id         BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  code       VARCHAR(30)  NOT NULL,                    -- cash, mobile_money, bank...
  name       VARCHAR(100) NOT NULL,
  is_active  TINYINT(1) NOT NULL DEFAULT 1,
  created_at TIMESTAMP NULL,
  updated_at TIMESTAMP NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_payment_methods_code (code)
) ENGINE=InnoDB;

CREATE TABLE cash_sessions (
  id               BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  agency_id        BIGINT UNSIGNED NOT NULL,
  counter_id       BIGINT UNSIGNED NOT NULL,
  user_id          BIGINT UNSIGNED NOT NULL,           -- caissier / agent
  opened_at        DATETIME NOT NULL,
  closed_at        DATETIME NULL,
  opening_amount   DECIMAL(14,2) NOT NULL DEFAULT 0,
  expected_amount  DECIMAL(14,2) NULL,                 -- calculé à la clôture
  closing_amount   DECIMAL(14,2) NULL,                 -- compté physiquement
  difference       DECIMAL(14,2) NULL,                 -- écart
  status           ENUM('open','closed') NOT NULL DEFAULT 'open',
  notes            TEXT NULL,
  created_at       TIMESTAMP NULL,
  updated_at       TIMESTAMP NULL,
  PRIMARY KEY (id),
  KEY idx_cash_sessions_status (counter_id, status),
  KEY idx_cash_sessions_opened (opened_at),
  CONSTRAINT fk_cs_agency  FOREIGN KEY (agency_id)  REFERENCES agencies(id),
  CONSTRAINT fk_cs_counter FOREIGN KEY (counter_id) REFERENCES counters(id),
  CONSTRAINT fk_cs_user    FOREIGN KEY (user_id)    REFERENCES users(id)
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- 7. TICKETS
-- ------------------------------------------------------------
CREATE TABLE tickets (
  id               BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  number           VARCHAR(30) NOT NULL,               -- TKT-2026-000125
  trip_id          BIGINT UNSIGNED NOT NULL,
  customer_id      BIGINT UNSIGNED NULL,
  passenger_name   VARCHAR(150) NOT NULL,
  passenger_phone  VARCHAR(30)  NULL,
  seat_number      VARCHAR(10)  NULL,
  price            DECIMAL(14,2) NOT NULL,
  amount_paid      DECIMAL(14,2) NOT NULL DEFAULT 0,
  payment_status   ENUM('unpaid','partial','paid','refunded') NOT NULL DEFAULT 'unpaid',
  status           ENUM('issued','validated','cancelled','expired') NOT NULL DEFAULT 'issued',
  agency_id        BIGINT UNSIGNED NOT NULL,           -- agence de vente
  counter_id       BIGINT UNSIGNED NULL,
  cash_session_id  BIGINT UNSIGNED NULL,
  sold_by          BIGINT UNSIGNED NOT NULL,
  validated_by     BIGINT UNSIGNED NULL,
  validated_at     DATETIME NULL,
  cancelled_by     BIGINT UNSIGNED NULL,
  cancelled_at     DATETIME NULL,
  cancel_reason    VARCHAR(255) NULL,
  authorized_by    BIGINT UNSIGNED NULL,               -- autorisation d'annulation
  qr_token         VARCHAR(64) NULL,
  created_at       TIMESTAMP NULL,
  updated_at       TIMESTAMP NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_tickets_number (number),
  UNIQUE KEY uq_tickets_qr (qr_token),
  KEY idx_tickets_trip (trip_id),
  KEY idx_tickets_agency_date (agency_id, created_at),
  KEY idx_tickets_status (status),
  CONSTRAINT fk_tickets_trip     FOREIGN KEY (trip_id)         REFERENCES trips(id),
  CONSTRAINT fk_tickets_customer FOREIGN KEY (customer_id)     REFERENCES customers(id) ON DELETE SET NULL,
  CONSTRAINT fk_tickets_agency   FOREIGN KEY (agency_id)       REFERENCES agencies(id),
  CONSTRAINT fk_tickets_counter  FOREIGN KEY (counter_id)      REFERENCES counters(id)  ON DELETE SET NULL,
  CONSTRAINT fk_tickets_session  FOREIGN KEY (cash_session_id) REFERENCES cash_sessions(id) ON DELETE SET NULL,
  CONSTRAINT fk_tickets_seller   FOREIGN KEY (sold_by)         REFERENCES users(id),
  CONSTRAINT fk_tickets_valid    FOREIGN KEY (validated_by)    REFERENCES users(id) ON DELETE SET NULL,
  CONSTRAINT fk_tickets_cancel   FOREIGN KEY (cancelled_by)    REFERENCES users(id) ON DELETE SET NULL,
  CONSTRAINT fk_tickets_auth     FOREIGN KEY (authorized_by)   REFERENCES users(id) ON DELETE SET NULL
) ENGINE=InnoDB;

-- Empêche deux tickets sur le même siège d'un voyage (siège libéré si annulé : seat_number mis à NULL
-- par le service Laravel au moment de l'annulation, la contrainte ne s'applique pas aux NULL).
ALTER TABLE tickets ADD UNIQUE KEY uq_tickets_trip_seat (trip_id, seat_number);

-- ------------------------------------------------------------
-- 8. COLIS ET COURRIERS
-- ------------------------------------------------------------
CREATE TABLE parcels (
  id                    BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  reference             VARCHAR(30) NOT NULL,          -- COL-2026-000845
  kind                  ENUM('parcel','mail') NOT NULL DEFAULT 'parcel',
  parcel_type           ENUM('envelope','small','medium','large','heavy','other') NOT NULL DEFAULT 'small',
  description           VARCHAR(255) NULL,
  weight_kg             DECIMAL(10,2) NULL,
  quantity              SMALLINT UNSIGNED NOT NULL DEFAULT 1,

  -- Expéditeur
  sender_customer_id    BIGINT UNSIGNED NULL,
  sender_name           VARCHAR(150) NOT NULL,
  sender_phone          VARCHAR(30)  NULL,
  sender_address        VARCHAR(255) NULL,

  -- Destinataire
  recipient_customer_id BIGINT UNSIGNED NULL,
  recipient_name        VARCHAR(150) NOT NULL,
  recipient_phone       VARCHAR(30)  NULL,
  recipient_address     VARCHAR(255) NULL,

  -- Agences
  origin_agency_id      BIGINT UNSIGNED NOT NULL,
  destination_agency_id BIGINT UNSIGNED NOT NULL,
  current_agency_id     BIGINT UNSIGNED NULL,          -- où se trouve le colis (NULL = en route)
  current_trip_id       BIGINT UNSIGNED NULL,          -- véhicule/voyage actuel

  -- Finances
  transport_fee         DECIMAL(14,2) NOT NULL DEFAULT 0,
  extra_fee             DECIMAL(14,2) NOT NULL DEFAULT 0,
  total_amount          DECIMAL(14,2) NOT NULL DEFAULT 0,
  amount_paid           DECIMAL(14,2) NOT NULL DEFAULT 0,
  balance_due           DECIMAL(14,2) NOT NULL DEFAULT 0,
  payment_status        ENUM('unpaid','partial','paid') NOT NULL DEFAULT 'unpaid',
  paid_at_destination   TINYINT(1) NOT NULL DEFAULT 0, -- port dû

  status                ENUM('registered','loaded','in_transit','arrived','available','delivered','returned','lost','cancelled')
                        NOT NULL DEFAULT 'registered',

  counter_id            BIGINT UNSIGNED NULL,
  cash_session_id       BIGINT UNSIGNED NULL,
  registered_by         BIGINT UNSIGNED NOT NULL,
  qr_token              VARCHAR(64) NULL,
  created_at            TIMESTAMP NULL,
  updated_at            TIMESTAMP NULL,
  deleted_at            TIMESTAMP NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_parcels_reference (reference),
  UNIQUE KEY uq_parcels_qr (qr_token),
  KEY idx_parcels_status (status),
  KEY idx_parcels_origin (origin_agency_id, created_at),
  KEY idx_parcels_dest (destination_agency_id, status),
  KEY idx_parcels_sender_phone (sender_phone),
  KEY idx_parcels_recipient_phone (recipient_phone),
  CONSTRAINT fk_parcels_sender_c  FOREIGN KEY (sender_customer_id)    REFERENCES customers(id) ON DELETE SET NULL,
  CONSTRAINT fk_parcels_recip_c   FOREIGN KEY (recipient_customer_id) REFERENCES customers(id) ON DELETE SET NULL,
  CONSTRAINT fk_parcels_origin    FOREIGN KEY (origin_agency_id)      REFERENCES agencies(id),
  CONSTRAINT fk_parcels_dest      FOREIGN KEY (destination_agency_id) REFERENCES agencies(id),
  CONSTRAINT fk_parcels_current   FOREIGN KEY (current_agency_id)     REFERENCES agencies(id) ON DELETE SET NULL,
  CONSTRAINT fk_parcels_trip      FOREIGN KEY (current_trip_id)       REFERENCES trips(id)    ON DELETE SET NULL,
  CONSTRAINT fk_parcels_counter   FOREIGN KEY (counter_id)            REFERENCES counters(id) ON DELETE SET NULL,
  CONSTRAINT fk_parcels_session   FOREIGN KEY (cash_session_id)       REFERENCES cash_sessions(id) ON DELETE SET NULL,
  CONSTRAINT fk_parcels_user      FOREIGN KEY (registered_by)         REFERENCES users(id)
) ENGINE=InnoDB;

-- Historique complet des mouvements (traçabilité)
CREATE TABLE parcel_movements (
  id               BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  parcel_id        BIGINT UNSIGNED NOT NULL,
  event            ENUM('registered','loaded','departed','in_transit','arrived','available','delivered','returned','incident','cancelled') NOT NULL,
  from_agency_id   BIGINT UNSIGNED NULL,
  to_agency_id     BIGINT UNSIGNED NULL,
  agency_id        BIGINT UNSIGNED NULL,               -- agence où l'événement a lieu
  trip_id          BIGINT UNSIGNED NULL,
  user_id          BIGINT UNSIGNED NOT NULL,
  note             VARCHAR(255) NULL,
  occurred_at      DATETIME NOT NULL,
  created_at       TIMESTAMP NULL,
  PRIMARY KEY (id),
  KEY idx_pm_parcel (parcel_id, occurred_at),
  CONSTRAINT fk_pm_parcel FOREIGN KEY (parcel_id)      REFERENCES parcels(id) ON DELETE CASCADE,
  CONSTRAINT fk_pm_from   FOREIGN KEY (from_agency_id) REFERENCES agencies(id) ON DELETE SET NULL,
  CONSTRAINT fk_pm_to     FOREIGN KEY (to_agency_id)   REFERENCES agencies(id) ON DELETE SET NULL,
  CONSTRAINT fk_pm_agency FOREIGN KEY (agency_id)      REFERENCES agencies(id) ON DELETE SET NULL,
  CONSTRAINT fk_pm_trip   FOREIGN KEY (trip_id)        REFERENCES trips(id)    ON DELETE SET NULL,
  CONSTRAINT fk_pm_user   FOREIGN KEY (user_id)        REFERENCES users(id)
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- 9. TRANSFERTS ENTRE AGENCES
-- ------------------------------------------------------------
CREATE TABLE transfers (
  id               BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  reference        VARCHAR(30) NOT NULL,               -- TRF-2026-000045 (bordereau d'expédition)
  trip_id          BIGINT UNSIGNED NULL,
  from_agency_id   BIGINT UNSIGNED NOT NULL,
  to_agency_id     BIGINT UNSIGNED NOT NULL,
  status           ENUM('preparing','departed','arrived','closed','cancelled') NOT NULL DEFAULT 'preparing',
  departed_at      DATETIME NULL,
  arrived_at       DATETIME NULL,
  dispatched_by    BIGINT UNSIGNED NULL,
  received_by      BIGINT UNSIGNED NULL,
  notes            TEXT NULL,
  created_at       TIMESTAMP NULL,
  updated_at       TIMESTAMP NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_transfers_reference (reference),
  KEY idx_transfers_status (status),
  CONSTRAINT fk_tr_trip  FOREIGN KEY (trip_id)        REFERENCES trips(id)    ON DELETE SET NULL,
  CONSTRAINT fk_tr_from  FOREIGN KEY (from_agency_id) REFERENCES agencies(id),
  CONSTRAINT fk_tr_to    FOREIGN KEY (to_agency_id)   REFERENCES agencies(id),
  CONSTRAINT fk_tr_disp  FOREIGN KEY (dispatched_by)  REFERENCES users(id)    ON DELETE SET NULL,
  CONSTRAINT fk_tr_recv  FOREIGN KEY (received_by)    REFERENCES users(id)    ON DELETE SET NULL
) ENGINE=InnoDB;

-- Colis contenus dans un transfert, avec vérification à l'arrivée
CREATE TABLE transfer_parcels (
  id            BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  transfer_id   BIGINT UNSIGNED NOT NULL,
  parcel_id     BIGINT UNSIGNED NOT NULL,
  received      TINYINT(1) NOT NULL DEFAULT 0,
  condition_note VARCHAR(255) NULL,                    -- colis abîmé, manquant...
  received_at   DATETIME NULL,
  created_at    TIMESTAMP NULL,
  updated_at    TIMESTAMP NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_tp (transfer_id, parcel_id),
  CONSTRAINT fk_tp_transfer FOREIGN KEY (transfer_id) REFERENCES transfers(id) ON DELETE CASCADE,
  CONSTRAINT fk_tp_parcel   FOREIGN KEY (parcel_id)   REFERENCES parcels(id)   ON DELETE CASCADE
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- 10. LIVRAISONS / REMISES
-- ------------------------------------------------------------
CREATE TABLE deliveries (
  id                 BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  parcel_id          BIGINT UNSIGNED NOT NULL,
  agency_id          BIGINT UNSIGNED NOT NULL,
  mode               ENUM('pickup','home') NOT NULL DEFAULT 'pickup',
  delivery_address   VARCHAR(255) NULL,
  delivered_by       BIGINT UNSIGNED NOT NULL,         -- agent ou livreur
  received_by_name   VARCHAR(150) NOT NULL,            -- personne qui a retiré
  received_by_phone  VARCHAR(30)  NULL,
  id_document        VARCHAR(60)  NULL,
  signature_path     VARCHAR(255) NULL,                -- preuve de réception
  photo_path         VARCHAR(255) NULL,
  amount_collected   DECIMAL(14,2) NOT NULL DEFAULT 0, -- solde encaissé à la remise
  status             ENUM('pending','out_for_delivery','delivered','failed') NOT NULL DEFAULT 'pending',
  delivered_at       DATETIME NULL,
  notes              VARCHAR(255) NULL,
  created_at         TIMESTAMP NULL,
  updated_at         TIMESTAMP NULL,
  PRIMARY KEY (id),
  KEY idx_deliveries_parcel (parcel_id),
  KEY idx_deliveries_status (status),
  CONSTRAINT fk_del_parcel FOREIGN KEY (parcel_id)    REFERENCES parcels(id) ON DELETE CASCADE,
  CONSTRAINT fk_del_agency FOREIGN KEY (agency_id)    REFERENCES agencies(id),
  CONSTRAINT fk_del_user   FOREIGN KEY (delivered_by) REFERENCES users(id)
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- 11. PAIEMENTS, DÉPENSES, TRANSACTIONS DE CAISSE
-- ------------------------------------------------------------
CREATE TABLE payments (
  id                 BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  reference          VARCHAR(30) NOT NULL,             -- PAY-2026-000310
  payable_type       VARCHAR(50) NOT NULL,             -- 'ticket' ou 'parcel'
  payable_id         BIGINT UNSIGNED NOT NULL,
  amount             DECIMAL(14,2) NOT NULL,
  payment_method_id  BIGINT UNSIGNED NOT NULL,
  transaction_ref    VARCHAR(100) NULL,                -- n° mobile money / banque
  agency_id          BIGINT UNSIGNED NOT NULL,
  cash_session_id    BIGINT UNSIGNED NULL,
  received_by        BIGINT UNSIGNED NOT NULL,
  status             ENUM('completed','refunded','cancelled') NOT NULL DEFAULT 'completed',
  paid_at            DATETIME NOT NULL,
  created_at         TIMESTAMP NULL,
  updated_at         TIMESTAMP NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_payments_reference (reference),
  KEY idx_payments_payable (payable_type, payable_id),
  KEY idx_payments_agency_date (agency_id, paid_at),
  CONSTRAINT fk_pay_method  FOREIGN KEY (payment_method_id) REFERENCES payment_methods(id),
  CONSTRAINT fk_pay_agency  FOREIGN KEY (agency_id)         REFERENCES agencies(id),
  CONSTRAINT fk_pay_session FOREIGN KEY (cash_session_id)   REFERENCES cash_sessions(id) ON DELETE SET NULL,
  CONSTRAINT fk_pay_user    FOREIGN KEY (received_by)       REFERENCES users(id)
) ENGINE=InnoDB;

CREATE TABLE expenses (
  id               BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  agency_id        BIGINT UNSIGNED NOT NULL,
  cash_session_id  BIGINT UNSIGNED NULL,
  category         VARCHAR(80) NOT NULL,               -- carburant, entretien, salaire, loyer...
  description      VARCHAR(255) NULL,
  amount           DECIMAL(14,2) NOT NULL,
  expense_date     DATE NOT NULL,
  status           ENUM('pending','approved','rejected') NOT NULL DEFAULT 'approved',
  created_by       BIGINT UNSIGNED NOT NULL,
  approved_by      BIGINT UNSIGNED NULL,
  attachment_path  VARCHAR(255) NULL,
  created_at       TIMESTAMP NULL,
  updated_at       TIMESTAMP NULL,
  deleted_at       TIMESTAMP NULL,
  PRIMARY KEY (id),
  KEY idx_expenses_agency_date (agency_id, expense_date),
  CONSTRAINT fk_exp_agency   FOREIGN KEY (agency_id)       REFERENCES agencies(id),
  CONSTRAINT fk_exp_session  FOREIGN KEY (cash_session_id) REFERENCES cash_sessions(id) ON DELETE SET NULL,
  CONSTRAINT fk_exp_creator  FOREIGN KEY (created_by)      REFERENCES users(id),
  CONSTRAINT fk_exp_approver FOREIGN KEY (approved_by)     REFERENCES users(id) ON DELETE SET NULL
) ENGINE=InnoDB;

CREATE TABLE cash_transactions (
  id               BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  cash_session_id  BIGINT UNSIGNED NOT NULL,
  type             ENUM('in','out') NOT NULL,
  category         ENUM('ticket','parcel','delivery_balance','expense','deposit','withdrawal','adjustment','other') NOT NULL,
  amount           DECIMAL(14,2) NOT NULL,
  payment_id       BIGINT UNSIGNED NULL,
  expense_id       BIGINT UNSIGNED NULL,
  description      VARCHAR(255) NULL,
  user_id          BIGINT UNSIGNED NOT NULL,
  occurred_at      DATETIME NOT NULL,
  created_at       TIMESTAMP NULL,
  PRIMARY KEY (id),
  KEY idx_ct_session (cash_session_id, occurred_at),
  CONSTRAINT fk_ct_session FOREIGN KEY (cash_session_id) REFERENCES cash_sessions(id),
  CONSTRAINT fk_ct_payment FOREIGN KEY (payment_id)      REFERENCES payments(id) ON DELETE SET NULL,
  CONSTRAINT fk_ct_expense FOREIGN KEY (expense_id)      REFERENCES expenses(id) ON DELETE SET NULL,
  CONSTRAINT fk_ct_user    FOREIGN KEY (user_id)         REFERENCES users(id)
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- 12. NUMÉROTATION AUTOMATIQUE (TKT-2026-000125, COL-2026-000845...)
-- ------------------------------------------------------------
CREATE TABLE document_sequences (
  id           BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  prefix       VARCHAR(10) NOT NULL,                   -- TKT, COL, TRF, PAY
  year         SMALLINT UNSIGNED NOT NULL,
  last_number  INT UNSIGNED NOT NULL DEFAULT 0,
  updated_at   TIMESTAMP NULL,
  PRIMARY KEY (id),
  UNIQUE KEY uq_sequences (prefix, year)
) ENGINE=InnoDB;

-- ------------------------------------------------------------
-- 13. NOTIFICATIONS ET JOURNAL D'ACTIVITÉ
-- ------------------------------------------------------------
-- Structure standard Laravel (php artisan notifications:table)
CREATE TABLE notifications (
  id              CHAR(36) NOT NULL,
  type            VARCHAR(255) NOT NULL,
  notifiable_type VARCHAR(255) NOT NULL,
  notifiable_id   BIGINT UNSIGNED NOT NULL,
  data            TEXT NOT NULL,
  read_at         TIMESTAMP NULL,
  created_at      TIMESTAMP NULL,
  updated_at      TIMESTAMP NULL,
  PRIMARY KEY (id),
  KEY idx_notifiable (notifiable_type, notifiable_id)
) ENGINE=InnoDB;

CREATE TABLE activity_logs (
  id            BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  user_id       BIGINT UNSIGNED NULL,
  agency_id     BIGINT UNSIGNED NULL,
  action        VARCHAR(100) NOT NULL,                 -- ticket.created, parcel.delivered...
  subject_type  VARCHAR(50)  NULL,
  subject_id    BIGINT UNSIGNED NULL,
  properties    JSON NULL,                             -- anciennes / nouvelles valeurs
  ip_address    VARCHAR(45) NULL,
  user_agent    VARCHAR(255) NULL,
  created_at    TIMESTAMP NULL,
  PRIMARY KEY (id),
  KEY idx_al_user (user_id, created_at),
  KEY idx_al_subject (subject_type, subject_id),
  KEY idx_al_agency (agency_id, created_at),
  CONSTRAINT fk_al_user   FOREIGN KEY (user_id)   REFERENCES users(id)    ON DELETE SET NULL,
  CONSTRAINT fk_al_agency FOREIGN KEY (agency_id) REFERENCES agencies(id) ON DELETE SET NULL
) ENGINE=InnoDB;

SET FOREIGN_KEY_CHECKS = 1;

-- ------------------------------------------------------------
-- DONNÉES DE BASE (illustratives)
-- ------------------------------------------------------------
INSERT INTO payment_methods (code, name, is_active, created_at, updated_at) VALUES
  ('cash',         'Espèces',      1, NOW(), NOW()),
  ('mobile_money', 'Mobile Money', 1, NOW(), NOW()),
  ('bank',         'Banque',       1, NOW(), NOW());

INSERT INTO agencies (code, name, city, is_active, created_at, updated_at) VALUES
  ('AG001', 'Agence principale', 'Bujumbura', 1, NOW(), NOW()),
  ('AG002', 'Agence Uvira',      'Uvira',     1, NOW(), NOW()),
  ('AG003', 'Agence Gitega',     'Gitega',    1, NOW(), NOW()),
  ('AG004', 'Agence Ngozi',      'Ngozi',     1, NOW(), NOW());

INSERT INTO document_sequences (prefix, year, last_number, updated_at) VALUES
  ('TKT', 2026, 0, NOW()),
  ('COL', 2026, 0, NOW()),
  ('TRF', 2026, 0, NOW()),
  ('PAY', 2026, 0, NOW());
