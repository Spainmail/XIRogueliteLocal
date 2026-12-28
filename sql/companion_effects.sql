SET SQL_MODE="NO_AUTO_VALUE_ON_ZERO";

/*!40101 SET NAMES utf8mb4 */;

--
-- Status effects that a companion takes to the next zone, like char_effects
--

DROP TABLE IF EXISTS `companion_effects`;
CREATE TABLE IF NOT EXISTS `companion_effects` (
  `companionid` int(10) unsigned NOT NULL,
  `effectid` smallint(5) unsigned NOT NULL,
  `icon` smallint(5) unsigned NOT NULL DEFAULT 0,
  `power` smallint(5) unsigned NOT NULL DEFAULT 0,
  `tick` int(10) unsigned NOT NULL DEFAULT 0,
  `duration` int(10) unsigned NOT NULL DEFAULT 0,
  `subid` int(10) unsigned NOT NULL DEFAULT 0,
  `subpower` smallint(5) unsigned NOT NULL DEFAULT 0,
  `tier` smallint(5) unsigned NOT NULL DEFAULT 0,
  `flags` int(10) unsigned NOT NULL DEFAULT 0,
  `timestamp` int(10) unsigned NOT NULL DEFAULT 0,
  `sourcetype` smallint(5) unsigned NOT NULL DEFAULT 0,
  `sourcetypeparam` int(10) unsigned NOT NULL DEFAULT 0,
  `originid` int(10) unsigned NOT NULL DEFAULT 0,
  KEY `companionid` (`companionid`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
