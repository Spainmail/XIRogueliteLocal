SET SQL_MODE="NO_AUTO_VALUE_ON_ZERO";

/*!40101 SET NAMES utf8mb4 */;

--
-- Roguelite job points per job, and which jobs were unlocked with merits. The starting jobs are in data/roguelite/jobs
--

DROP TABLE IF EXISTS `roguelite_jobs`;
CREATE TABLE IF NOT EXISTS `roguelite_jobs` (
  `accid` int(10) unsigned NOT NULL,
  `job` tinyint(2) unsigned NOT NULL,
  `points` int(10) unsigned NOT NULL DEFAULT 0,
  `unlocked` tinyint(1) unsigned NOT NULL DEFAULT 0,
  PRIMARY KEY (`accid`,`job`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
