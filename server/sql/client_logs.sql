CREATE TABLE client_logs (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  log_id VARCHAR(32) NOT NULL COMMENT '8位查询码',
  user_id BIGINT UNSIGNED NOT NULL,
  device_code VARCHAR(32) NOT NULL,
  platform VARCHAR(16) NOT NULL COMMENT 'macos/ios/android/windows',
  app_version VARCHAR(32) DEFAULT '',
  start_time DATETIME(3) NOT NULL,
  end_time DATETIME(3) NOT NULL,
  entry_count INT UNSIGNED DEFAULT 0,
  created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE INDEX idx_log_id (log_id),
  INDEX idx_user_device (user_id, device_code)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE client_log_entries (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  log_id VARCHAR(32) NOT NULL,
  timestamp DATETIME(3) NOT NULL COMMENT '毫秒精度',
  level TINYINT UNSIGNED NOT NULL DEFAULT 1 COMMENT '0=debug 1=info 2=warn 3=error',
  category VARCHAR(32) NOT NULL COMMENT 'lifecycle/page/action/network/error/custom',
  event VARCHAR(128) NOT NULL,
  detail JSON DEFAULT NULL,
  INDEX idx_log_id_ts (log_id, timestamp),
  INDEX idx_log_category (log_id, category)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
