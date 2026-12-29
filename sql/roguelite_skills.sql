SET SQL_MODE="NO_AUTO_VALUE_ON_ZERO";

/*!40101 SET NAMES utf8mb4 */;

--
-- Skill ranks bought for each job, by the name of the skill in data/roguelite/jobs
--

DROP TABLE IF EXISTS `roguelite_skills`;
CREATE TABLE IF NOT EXISTS `roguelite_skills` (
  `accid` int(10) unsigned NOT NULL,
  `job` tinyint(2) unsigned NOT NULL,
  `skill` varchar(32) NOT NULL,
  `steps` tinyint(2) unsigned NOT NULL DEFAULT 1,
  PRIMARY KEY (`accid`,`job`,`skill`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
