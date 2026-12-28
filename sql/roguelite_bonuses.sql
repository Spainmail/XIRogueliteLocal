SET SQL_MODE="NO_AUTO_VALUE_ON_ZERO";

/*!40101 SET NAMES utf8mb4 */;

--
-- Level bonuses bought for each job. support = 1 is the second purchase, for use as a support job
--

DROP TABLE IF EXISTS `roguelite_bonuses`;
CREATE TABLE IF NOT EXISTS `roguelite_bonuses` (
  `accid` int(10) unsigned NOT NULL,
  `job` tinyint(2) unsigned NOT NULL,
  `level` tinyint(2) unsigned NOT NULL,
  `support` tinyint(1) unsigned NOT NULL DEFAULT 0,
  PRIMARY KEY (`accid`,`job`,`level`,`support`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
