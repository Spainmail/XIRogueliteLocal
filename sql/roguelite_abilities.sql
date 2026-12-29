SET SQL_MODE="NO_AUTO_VALUE_ON_ZERO";

/*!40101 SET NAMES utf8mb4 */;

--
-- Abilities a job learns sooner, by their name in data/roguelite/jobs. support = 1 is the second purchase, for use as a support job
--

DROP TABLE IF EXISTS `roguelite_abilities`;
CREATE TABLE IF NOT EXISTS `roguelite_abilities` (
  `accid` int(10) unsigned NOT NULL,
  `job` tinyint(2) unsigned NOT NULL,
  `ability` varchar(48) NOT NULL,
  `support` tinyint(1) unsigned NOT NULL DEFAULT 0,
  `steps` tinyint(2) unsigned NOT NULL DEFAULT 1,
  PRIMARY KEY (`accid`,`job`,`ability`,`support`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
