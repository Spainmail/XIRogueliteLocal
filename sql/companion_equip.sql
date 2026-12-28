SET SQL_MODE="NO_AUTO_VALUE_ON_ZERO";

/*!40101 SET NAMES utf8mb4 */;

--
-- Gear a companion holds, kept separately for each main job. The items live here, not in char_inventory
--

DROP TABLE IF EXISTS `companion_equip`;
CREATE TABLE IF NOT EXISTS `companion_equip` (
  `companionid` int(10) unsigned NOT NULL,
  `job` tinyint(2) unsigned NOT NULL,
  `slot` tinyint(2) unsigned NOT NULL,
  `itemid` smallint(5) unsigned NOT NULL,
  `signature` varchar(20) NOT NULL DEFAULT '',
  `extra` blob(24) DEFAULT NULL,
  PRIMARY KEY (`companionid`,`job`,`slot`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
