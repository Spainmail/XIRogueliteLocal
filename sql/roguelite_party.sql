SET SQL_MODE="NO_AUTO_VALUE_ON_ZERO";

/*!40101 SET NAMES utf8mb4 */;

--
-- The companions made in the launcher. The server makes a character for each and fills in its charid
--

DROP TABLE IF EXISTS `roguelite_party`;
CREATE TABLE IF NOT EXISTS `roguelite_party` (
  `id` int(10) unsigned NOT NULL AUTO_INCREMENT,
  `accid` int(10) unsigned NOT NULL,
  `name` varchar(15) NOT NULL,
  `race` tinyint(2) unsigned NOT NULL,
  `face` tinyint(2) unsigned NOT NULL DEFAULT 0,
  `job` tinyint(2) unsigned NOT NULL,
  `subjob` tinyint(2) unsigned NOT NULL DEFAULT 0 COMMENT '0 is none',
  `position` tinyint(2) unsigned NOT NULL DEFAULT 0 COMMENT '0 stays home, 1 to 5 is the order in the party',
  `charid` int(10) unsigned NOT NULL DEFAULT 0 COMMENT '0 until the server has made the character',
  PRIMARY KEY (`id`),
  UNIQUE KEY `name` (`name`),
  KEY `accid` (`accid`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci;
