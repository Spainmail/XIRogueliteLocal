SET SQL_MODE="NO_AUTO_VALUE_ON_ZERO";

/*!40101 SET NAMES utf8mb4 */;

--
-- Player-made party members. See src/map/utils/companionutils.h
--

DROP TABLE IF EXISTS `companions`;
CREATE TABLE IF NOT EXISTS `companions` (
  `id` int(10) unsigned NOT NULL AUTO_INCREMENT,
  `charid` int(10) unsigned NOT NULL,
  `name` varchar(15) NOT NULL,
  `race` tinyint(2) unsigned NOT NULL,
  `face` tinyint(2) unsigned NOT NULL DEFAULT 0,
  `mjob` tinyint(2) unsigned NOT NULL,
  `sjob` tinyint(2) unsigned NOT NULL DEFAULT 0,
  PRIMARY KEY (`id`),
  UNIQUE KEY `charid_name` (`charid`,`name`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
