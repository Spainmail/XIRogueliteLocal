SET SQL_MODE="NO_AUTO_VALUE_ON_ZERO";

/*!40101 SET NAMES utf8mb4 */;

--
-- Companions in the party, and how they were when they last left a zone. They stay here until they are dismissed or the player returns to the home point.
--

DROP TABLE IF EXISTS `companion_called`;
CREATE TABLE IF NOT EXISTS `companion_called` (
  `companionid` int(10) unsigned NOT NULL,
  `position` tinyint(3) unsigned NOT NULL DEFAULT 1,
  `hp` int(10) unsigned NOT NULL DEFAULT 0 COMMENT '0 if knocked out',
  `mp` int(10) unsigned NOT NULL DEFAULT 0,
  `tp` smallint(5) unsigned NOT NULL DEFAULT 0,
  PRIMARY KEY (`companionid`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
