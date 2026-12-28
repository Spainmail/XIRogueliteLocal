SET SQL_MODE="NO_AUTO_VALUE_ON_ZERO";

/*!40101 SET NAMES utf8mb4 */;

--
-- Job abilities that a companion can not use yet, like char_recast
--

DROP TABLE IF EXISTS `companion_recasts`;
CREATE TABLE IF NOT EXISTS `companion_recasts` (
  `companionid` int(10) unsigned NOT NULL,
  `id` smallint(5) unsigned NOT NULL,
  `time` int(10) unsigned NOT NULL DEFAULT 0,
  `recast` int(10) unsigned NOT NULL DEFAULT 0,
  PRIMARY KEY (`companionid`,`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
