SET SQL_MODE="NO_AUTO_VALUE_ON_ZERO";

/*!40101 SET NAMES utf8mb4 */;

--
-- Merit upgrades bought, by their id in data/roguelite/rules.json
--

DROP TABLE IF EXISTS `roguelite_upgrades`;
CREATE TABLE IF NOT EXISTS `roguelite_upgrades` (
  `accid` int(10) unsigned NOT NULL,
  `upgrade` varchar(32) NOT NULL,
  `rank` tinyint(2) unsigned NOT NULL DEFAULT 1,
  PRIMARY KEY (`accid`,`upgrade`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
