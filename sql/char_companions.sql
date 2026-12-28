SET SQL_MODE="NO_AUTO_VALUE_ON_ZERO";

/*!40101 SET NAMES utf8mb4 */;

--
-- Characters that belong to another character's player. See src/map/utils/companionutils.h
--

DROP TABLE IF EXISTS `char_companions`;
CREATE TABLE IF NOT EXISTS `char_companions` (
  `charid` int(10) unsigned NOT NULL,
  `ownerid` int(10) unsigned NOT NULL,
  `position` tinyint(2) unsigned NOT NULL DEFAULT 0,
  PRIMARY KEY (`charid`),
  KEY `ownerid` (`ownerid`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
