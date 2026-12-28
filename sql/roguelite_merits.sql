SET SQL_MODE="NO_AUTO_VALUE_ON_ZERO";

/*!40101 SET NAMES utf8mb4 */;

--
-- Roguelite merits an account has to spend. Not FFXI's own merit points
--

DROP TABLE IF EXISTS `roguelite_merits`;
CREATE TABLE IF NOT EXISTS `roguelite_merits` (
  `accid` int(10) unsigned NOT NULL,
  `merits` int(10) unsigned NOT NULL DEFAULT 0,
  PRIMARY KEY (`accid`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
