-- 设备安全设置表
CREATE TABLE IF NOT EXISTS `device_security` (
  `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `device_code` VARCHAR(9) NOT NULL COMMENT '关联设备码',
  `enable_random` TINYINT UNSIGNED NOT NULL DEFAULT 1 COMMENT '临时密码开关 1=开 0=关',
  `enable_permanent` TINYINT UNSIGNED NOT NULL DEFAULT 0 COMMENT '长期密码开关 1=开 0=关',
  `enable_confirm` TINYINT UNSIGNED NOT NULL DEFAULT 0 COMMENT '授权连接开关 1=开 0=关',
  `random_password` VARCHAR(6) NOT NULL DEFAULT '' COMMENT '随机密码(明文,需显示给用户)',
  `random_password_at` DATETIME NULL COMMENT '随机密码生成时间',
  `permanent_password` VARCHAR(32) NOT NULL DEFAULT '' COMMENT '长期密码(明文,可查看)',
  `created_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `updated_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_device_code` (`device_code`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='设备安全设置';

-- 黑名单表
CREATE TABLE IF NOT EXISTS `blacklist` (
  `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
  `owner_device_code` VARCHAR(9) NOT NULL COMMENT '黑名单拥有者设备码',
  `block_type` TINYINT UNSIGNED NOT NULL COMMENT '1=按用户 2=按设备',
  `block_user_id` BIGINT UNSIGNED NOT NULL DEFAULT 0 COMMENT '被拉黑用户ID',
  `block_device_code` VARCHAR(9) NOT NULL DEFAULT '' COMMENT '被拉黑设备码',
  `created_at` DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  KEY `idx_owner` (`owner_device_code`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COMMENT='黑名单';
