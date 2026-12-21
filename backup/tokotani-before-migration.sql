-- MySQL dump 10.13  Distrib 8.0.30, for Win64 (x86_64)
--
-- Host: 127.0.0.1    Database: tokotani
-- ------------------------------------------------------
-- Server version	8.0.30

/*!40101 SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT */;
/*!40101 SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS */;
/*!40101 SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION */;
/*!50503 SET NAMES utf8mb4 */;
/*!40103 SET @OLD_TIME_ZONE=@@TIME_ZONE */;
/*!40103 SET TIME_ZONE='+00:00' */;
/*!40014 SET @OLD_UNIQUE_CHECKS=@@UNIQUE_CHECKS, UNIQUE_CHECKS=0 */;
/*!40014 SET @OLD_FOREIGN_KEY_CHECKS=@@FOREIGN_KEY_CHECKS, FOREIGN_KEY_CHECKS=0 */;
/*!40101 SET @OLD_SQL_MODE=@@SQL_MODE, SQL_MODE='NO_AUTO_VALUE_ON_ZERO' */;
/*!40111 SET @OLD_SQL_NOTES=@@SQL_NOTES, SQL_NOTES=0 */;

--
-- Table structure for table `app_notifications`
--

DROP TABLE IF EXISTS `app_notifications`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `app_notifications` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `user_id` bigint unsigned NOT NULL,
  `title` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `message` text COLLATE utf8mb4_unicode_ci NOT NULL,
  `type` varchar(20) COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'order',
  `reference_id` bigint unsigned DEFAULT NULL,
  `is_read` tinyint(1) NOT NULL DEFAULT '0',
  `created_at` timestamp NULL DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `app_notifications_user_read_index` (`user_id`,`is_read`),
  KEY `app_notifications_user_time_index` (`user_id`,`created_at`),
  CONSTRAINT `app_notifications_user_id_foreign` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=11 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `app_notifications`
--

LOCK TABLES `app_notifications` WRITE;
/*!40000 ALTER TABLE `app_notifications` DISABLE KEYS */;
INSERT INTO `app_notifications` VALUES (1,2,'Permintaan Pembatalan Diajukan','Permintaan pembatalan pesanan #TRX0000000023 dengan alasan Saya menemukan harga yang lebih murah sedang menunggu persetujuan admin.','order',23,0,'2026-12-20 14:31:32','2026-12-20 14:31:32'),(2,2,'Pembatalan Disetujui Admin','Permintaan pembatalan pesanan #TRX0000000023 disetujui. Silakan lakukan konfirmasi akhir di detail pesanan.','order',23,0,'2026-12-20 14:32:38','2026-12-20 14:32:38'),(3,2,'Pembatalan Pesanan Selesai','Pesanan #TRX0000000023 telah dibatalkan. Pesanan belum dibayar; tidak ada dana yang perlu dikembalikan.','order',23,0,'2026-12-20 14:33:35','2026-12-20 14:33:35'),(4,2,'Riwayat Pesanan Dihapus','Pesanan #TRX0000000023 telah dihapus dari riwayat Anda.','order',23,0,'2026-12-20 14:33:43','2026-12-20 14:33:43'),(5,2,'Riwayat Pesanan Dihapus','Pesanan #TRX0000000001 telah dihapus dari riwayat Anda.','order',1,0,'2026-12-20 14:34:32','2026-12-20 14:34:32'),(6,2,'Riwayat Pesanan Dihapus','Pesanan #TRX0000000003 telah dihapus dari riwayat Anda.','order',3,0,'2026-12-20 14:34:48','2026-12-20 14:34:48'),(7,2,'Permintaan Pembatalan Diajukan','Permintaan pembatalan pesanan #TRX0000000022 dengan alasan Saya ingin mengubah metode pembayaran sedang menunggu persetujuan admin.','order',22,0,'2026-12-20 14:36:23','2026-12-20 14:36:23'),(8,2,'Pembatalan Disetujui Admin','Permintaan pembatalan pesanan #TRX0000000022 disetujui. Silakan lakukan konfirmasi akhir di detail pesanan.','order',22,0,'2026-12-20 14:36:42','2026-12-20 14:36:42'),(9,2,'Pembatalan Pesanan Selesai','Pesanan #TRX0000000022 telah dibatalkan. Pesanan belum dibayar; tidak ada dana yang perlu dikembalikan.','order',22,0,'2026-12-20 14:37:34','2026-12-20 14:37:34'),(10,2,'Riwayat Pesanan Dihapus','Pesanan #TRX0000000022 telah dihapus dari riwayat Anda.','order',22,0,'2026-12-20 14:37:41','2026-12-20 14:37:41');
/*!40000 ALTER TABLE `app_notifications` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `banners`
--

DROP TABLE IF EXISTS `banners`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `banners` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `judul` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `gambar` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `link` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `urutan` tinyint unsigned NOT NULL DEFAULT '0',
  `aktif` tinyint(1) NOT NULL DEFAULT '1',
  `created_at` timestamp NULL DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `banners`
--

LOCK TABLES `banners` WRITE;
/*!40000 ALTER TABLE `banners` DISABLE KEYS */;
/*!40000 ALTER TABLE `banners` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `cache`
--

DROP TABLE IF EXISTS `cache`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `cache` (
  `key` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `value` mediumtext COLLATE utf8mb4_unicode_ci NOT NULL,
  `expiration` bigint NOT NULL,
  PRIMARY KEY (`key`),
  KEY `cache_expiration_index` (`expiration`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `cache`
--

LOCK TABLES `cache` WRITE;
/*!40000 ALTER TABLE `cache` DISABLE KEYS */;
INSERT INTO `cache` VALUES ('tani-mart-cache-livewire-rate-limiter:16d36dff9abd246c67dfac3e63b993a169af77e6','i:1;',1797859403),('tani-mart-cache-livewire-rate-limiter:16d36dff9abd246c67dfac3e63b993a169af77e6:timer','i:1797859403;',1797859403);
/*!40000 ALTER TABLE `cache` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `cache_locks`
--

DROP TABLE IF EXISTS `cache_locks`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `cache_locks` (
  `key` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `owner` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `expiration` bigint NOT NULL,
  PRIMARY KEY (`key`),
  KEY `cache_locks_expiration_index` (`expiration`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `cache_locks`
--

LOCK TABLES `cache_locks` WRITE;
/*!40000 ALTER TABLE `cache_locks` DISABLE KEYS */;
/*!40000 ALTER TABLE `cache_locks` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `carts`
--

DROP TABLE IF EXISTS `carts`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `carts` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `customer_id` bigint unsigned NOT NULL DEFAULT '1',
  `product_id` bigint unsigned NOT NULL,
  `quantity` int unsigned NOT NULL DEFAULT '1',
  `created_at` timestamp NULL DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `carts_customer_id_product_id_unique` (`customer_id`,`product_id`),
  KEY `carts_product_id_foreign` (`product_id`),
  KEY `carts_customer_id_index` (`customer_id`),
  CONSTRAINT `carts_product_id_foreign` FOREIGN KEY (`product_id`) REFERENCES `products` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=11 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `carts`
--

LOCK TABLES `carts` WRITE;
/*!40000 ALTER TABLE `carts` DISABLE KEYS */;
INSERT INTO `carts` VALUES (10,1,5,2,'2026-12-07 03:44:51','2026-12-07 03:45:01');
/*!40000 ALTER TABLE `carts` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `categories`
--

DROP TABLE IF EXISTS `categories`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `categories` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `nama_kategori` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `gambar` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `created_at` timestamp NULL DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `categories_nama_kategori_unique` (`nama_kategori`)
) ENGINE=InnoDB AUTO_INCREMENT=18 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `categories`
--

LOCK TABLES `categories` WRITE;
/*!40000 ALTER TABLE `categories` DISABLE KEYS */;
INSERT INTO `categories` VALUES (8,'Sayuran Segar','categories/sayuranSegar/sayuran.jpg','2026-11-10 01:28:33','2026-11-16 15:43:49'),(9,'Kebutuhan Dapur','categories/kebutuhanDapur/cabai_rawit.jpg','2026-11-10 01:28:33','2026-11-10 01:28:33'),(10,'Kebutuhan Tani','categories/kebutuhanTani/pupuk.jpeg','2026-11-10 01:28:33','2026-11-10 01:28:33'),(11,'buah-buahan',NULL,'2026-11-10 15:34:34','2026-11-10 15:34:34'),(13,'Buah Segar','categories/kebutuhanDapur/buah.jpeg','2026-11-11 00:16:39','2026-11-16 15:43:49'),(14,'Umbi','categories/sayuranSegar/kentang.jpeg','2026-11-11 00:16:39','2026-11-16 15:43:49'),(15,'Bumbu Dapur','categories/kebutuhanDapur/cabai_rawit.jpg','2026-11-11 00:16:39','2026-11-16 15:43:49'),(16,'Biji-Bijian','categories/kebutuhanDapur/beras.jpeg','2026-11-11 00:16:39','2026-11-16 15:43:49'),(17,'Hasil Tani Lainnya','categories/kebutuhanTani/pupuk.jpeg','2026-11-11 00:16:39','2026-11-16 15:43:49');
/*!40000 ALTER TABLE `categories` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `couriers`
--

DROP TABLE IF EXISTS `couriers`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `couriers` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `nama` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `kode` varchar(20) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `tipe` varchar(20) COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'internal',
  `wilayah` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `tarif` bigint unsigned NOT NULL,
  `aktif` tinyint(1) NOT NULL DEFAULT '1',
  `deleted_at` timestamp NULL DEFAULT NULL,
  `created_at` timestamp NULL DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `couriers_nama_unique` (`nama`),
  UNIQUE KEY `couriers_kode_unique` (`kode`)
) ENGINE=InnoDB AUTO_INCREMENT=9 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `couriers`
--

LOCK TABLES `couriers` WRITE;
/*!40000 ALTER TABLE `couriers` DISABLE KEYS */;
INSERT INTO `couriers` VALUES (1,'Kurir Toko Area Dekat',NULL,'internal',NULL,10000,1,NULL,'2026-11-09 16:41:19','2026-11-16 15:43:49'),(2,'Kurir Toko Area Jauh',NULL,'internal',NULL,20000,1,NULL,'2026-11-09 16:41:19','2026-11-16 15:43:49'),(3,'Kurir Toko Area Sedang',NULL,'internal',NULL,15000,1,NULL,'2026-11-11 00:16:39','2026-11-16 15:43:49'),(4,'JNE','jne','external',NULL,0,1,NULL,'2026-12-12 03:11:10','2026-12-12 03:11:10'),(5,'POS Indonesia','pos','external',NULL,0,1,NULL,'2026-12-12 03:11:10','2026-12-12 03:11:10'),(6,'TIKI','tiki','external',NULL,0,1,NULL,'2026-12-12 03:11:10','2026-12-12 03:11:10'),(7,'SiCepat Express','sicepat','external',NULL,0,1,NULL,'2026-12-12 03:11:10','2026-12-12 03:11:10'),(8,'J&T Express','jnt','external',NULL,0,1,NULL,'2026-12-12 03:11:10','2026-12-12 03:11:10');
/*!40000 ALTER TABLE `couriers` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `failed_jobs`
--

DROP TABLE IF EXISTS `failed_jobs`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `failed_jobs` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `uuid` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `connection` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `queue` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `payload` longtext COLLATE utf8mb4_unicode_ci NOT NULL,
  `exception` longtext COLLATE utf8mb4_unicode_ci NOT NULL,
  `failed_at` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`id`),
  UNIQUE KEY `failed_jobs_uuid_unique` (`uuid`),
  KEY `failed_jobs_connection_queue_failed_at_index` (`connection`,`queue`,`failed_at`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `failed_jobs`
--

LOCK TABLES `failed_jobs` WRITE;
/*!40000 ALTER TABLE `failed_jobs` DISABLE KEYS */;
/*!40000 ALTER TABLE `failed_jobs` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `job_batches`
--

DROP TABLE IF EXISTS `job_batches`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `job_batches` (
  `id` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `name` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `total_jobs` int NOT NULL,
  `pending_jobs` int NOT NULL,
  `failed_jobs` int NOT NULL,
  `failed_job_ids` longtext COLLATE utf8mb4_unicode_ci NOT NULL,
  `options` mediumtext COLLATE utf8mb4_unicode_ci,
  `cancelled_at` int DEFAULT NULL,
  `created_at` int NOT NULL,
  `finished_at` int DEFAULT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `job_batches`
--

LOCK TABLES `job_batches` WRITE;
/*!40000 ALTER TABLE `job_batches` DISABLE KEYS */;
/*!40000 ALTER TABLE `job_batches` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `jobs`
--

DROP TABLE IF EXISTS `jobs`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `jobs` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `queue` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `payload` longtext COLLATE utf8mb4_unicode_ci NOT NULL,
  `attempts` smallint unsigned NOT NULL,
  `reserved_at` int unsigned DEFAULT NULL,
  `available_at` int unsigned NOT NULL,
  `created_at` int unsigned NOT NULL,
  PRIMARY KEY (`id`),
  KEY `jobs_queue_index` (`queue`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `jobs`
--

LOCK TABLES `jobs` WRITE;
/*!40000 ALTER TABLE `jobs` DISABLE KEYS */;
/*!40000 ALTER TABLE `jobs` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `keranjang`
--

DROP TABLE IF EXISTS `keranjang`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `keranjang` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `pelanggan_id` bigint unsigned NOT NULL,
  `product_id` bigint unsigned NOT NULL,
  `jumlah` int unsigned NOT NULL,
  `created_at` timestamp NULL DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `keranjang_pelanggan_id_product_id_unique` (`pelanggan_id`,`product_id`),
  KEY `keranjang_product_id_foreign` (`product_id`),
  CONSTRAINT `keranjang_pelanggan_id_foreign` FOREIGN KEY (`pelanggan_id`) REFERENCES `users` (`id`) ON DELETE CASCADE,
  CONSTRAINT `keranjang_product_id_foreign` FOREIGN KEY (`product_id`) REFERENCES `products` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=2 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `keranjang`
--

LOCK TABLES `keranjang` WRITE;
/*!40000 ALTER TABLE `keranjang` DISABLE KEYS */;
/*!40000 ALTER TABLE `keranjang` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `migrations`
--

DROP TABLE IF EXISTS `migrations`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `migrations` (
  `id` int unsigned NOT NULL AUTO_INCREMENT,
  `migration` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `batch` int NOT NULL,
  PRIMARY KEY (`id`)
) ENGINE=InnoDB AUTO_INCREMENT=34 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `migrations`
--

LOCK TABLES `migrations` WRITE;
/*!40000 ALTER TABLE `migrations` DISABLE KEYS */;
INSERT INTO `migrations` VALUES (1,'0001_01_01_000000_create_users_table',1),(2,'0001_01_01_000001_create_cache_table',1),(3,'0001_01_01_000002_create_jobs_table',1),(4,'2026_11_05_102743_create_products_table',1),(5,'2026_11_05_120000_create_checkout_tables',1),(6,'2026_11_05_143500_add_idempotency_key_to_orders_table',1),(7,'2026_11_07_000000_backfill_product_category_ids',2),(8,'2026_11_07_000001_add_is_admin_to_users_table',2),(9,'2026_11_07_190000_create_carts_table',3),(10,'2026_11_08_000000_add_gambar_to_products_table',4),(11,'2026_11_08_000001_add_gambar_to_categories_table',4),(12,'2026_11_08_000002_add_shipping_fields_to_orders_table',4),(13,'2026_11_08_000003_create_product_images_table',4),(14,'2026_11_08_000005_create_banners_table',4),(15,'2026_11_08_000006_add_customer_id_to_orders_table',5),(16,'2019_12_14_000001_create_personal_access_tokens_table',6),(17,'2026_11_08_000001_create_keranjang_table',6),(18,'2026_11_08_000002_add_wilayah_to_couriers_table',6),(19,'2026_11_08_000003_add_transaction_fields_to_orders_table',6),(20,'2026_11_08_000004_add_nama_produk_to_order_items_table',6),(21,'2026_11_08_000005_add_idempotency_hash_to_orders_table',6),(22,'2026_11_09_000001_add_soft_deletes_to_couriers_table',6),(23,'2026_11_09_000002_add_role_to_users_table',6),(24,'2026_11_16_000001_add_location_coordinates_to_orders_table',7),(25,'2026_12_01_000001_add_shipping_integration_fields',7),(26,'2026_12_02_000001_backfill_product_weights',7),(27,'2026_12_02_000002_add_tipe_to_couriers_table',7),(28,'2026_12_13_000001_create_payment_transactions_table',7),(29,'2026_12_16_000001_add_order_management_fields_to_orders_table',7),(30,'2026_12_17_000001_add_query_indexes',7),(31,'2026_12_19_000001_create_product_ratings_table',7),(32,'2026_12_20_000002_add_tracking_cancellation_notifications',7),(33,'2026_12_20_101019_2026_12_20_000001_add_avatar_to_users_table',7);
/*!40000 ALTER TABLE `migrations` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `order_items`
--

DROP TABLE IF EXISTS `order_items`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `order_items` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `order_id` bigint unsigned NOT NULL,
  `product_id` bigint unsigned NOT NULL,
  `nama_produk` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `quantity` int unsigned NOT NULL,
  `harga_satuan` bigint unsigned NOT NULL,
  `subtotal` bigint unsigned NOT NULL,
  `created_at` timestamp NULL DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `order_items_order_id_product_id_unique` (`order_id`,`product_id`),
  KEY `order_items_product_id_foreign` (`product_id`),
  CONSTRAINT `order_items_order_id_foreign` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`) ON DELETE CASCADE,
  CONSTRAINT `order_items_product_id_foreign` FOREIGN KEY (`product_id`) REFERENCES `products` (`id`) ON DELETE RESTRICT
) ENGINE=InnoDB AUTO_INCREMENT=26 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `order_items`
--

LOCK TABLES `order_items` WRITE;
/*!40000 ALTER TABLE `order_items` DISABLE KEYS */;
INSERT INTO `order_items` VALUES (2,2,6,'Tomat',1,10000,10000,'2026-11-10 12:34:42','2026-11-10 12:34:42'),(3,3,17,'Pupuk',10,10000,100000,'2026-11-11 00:28:40','2026-11-11 00:28:40'),(4,4,6,'Tomat',3,10000,30000,'2026-11-11 01:08:35','2026-11-11 01:08:35'),(5,5,4,'Sayuran',1,10000,10000,'2026-11-16 14:24:13','2026-11-16 14:24:13'),(6,6,4,'Kangkung',1,4000,4000,'2026-12-12 03:45:22','2026-12-12 03:45:22'),(7,6,5,'Wortel',1,12000,12000,'2026-12-12 03:45:22','2026-12-12 03:45:22'),(8,7,4,'Kangkung',1,4000,4000,'2026-12-12 03:54:03','2026-12-12 03:54:03'),(9,8,4,'Kangkung',1,4000,4000,'2026-12-13 03:54:05','2026-12-13 03:54:05'),(15,14,4,'Kangkung',1,4000,4000,'2026-12-13 05:51:34','2026-12-13 05:51:34'),(16,15,4,'Kangkung',1,4000,4000,'2026-12-13 11:11:43','2026-12-13 11:11:43'),(17,16,4,'Kangkung',1,4000,4000,'2026-12-13 12:50:19','2026-12-13 12:50:19'),(18,17,12,'Minyak Sawit',1,32700,32700,'2026-12-16 07:50:52','2026-12-16 07:50:52'),(19,18,7,'Bawang Merah',1,32000,32000,'2026-12-16 08:19:03','2026-12-16 08:19:03'),(20,19,4,'Kangkung',1,4000,4000,'2026-12-17 05:54:06','2026-12-17 05:54:06'),(21,20,18,'Bayam Hijau',2,5000,10000,'2026-12-17 06:17:12','2026-12-17 06:17:12'),(22,20,26,'Cabai Rawit Merah',1,45000,45000,'2026-12-17 06:17:12','2026-12-17 06:17:12'),(23,21,4,'Kangkung',1,4000,4000,'2026-12-20 06:02:42','2026-12-20 06:02:42'),(24,22,4,'Kangkung',2,4000,8000,'2026-12-20 07:09:34','2026-12-20 07:09:34'),(25,23,26,'Cabai Rawit Merah',2,45000,90000,'2026-12-20 14:31:07','2026-12-20 14:31:07');
/*!40000 ALTER TABLE `order_items` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `order_status_histories`
--

DROP TABLE IF EXISTS `order_status_histories`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `order_status_histories` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `order_id` bigint unsigned NOT NULL,
  `status` varchar(40) COLLATE utf8mb4_unicode_ci NOT NULL,
  `step` varchar(40) COLLATE utf8mb4_unicode_ci NOT NULL,
  `title` varchar(120) COLLATE utf8mb4_unicode_ci NOT NULL,
  `description` text COLLATE utf8mb4_unicode_ci,
  `note` text COLLATE utf8mb4_unicode_ci,
  `tracking_number` varchar(100) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `source` varchar(20) COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'system',
  `occurred_at` timestamp NOT NULL,
  `created_at` timestamp NULL DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `order_status_histories_order_time_index` (`order_id`,`occurred_at`),
  CONSTRAINT `order_status_histories_order_id_foreign` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=6 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `order_status_histories`
--

LOCK TABLES `order_status_histories` WRITE;
/*!40000 ALTER TABLE `order_status_histories` DISABLE KEYS */;
INSERT INTO `order_status_histories` VALUES (1,23,'menunggu_pembayaran','created','Pesanan Dibuat','Pesanan berhasil dibuat dan menunggu pembayaran.',NULL,NULL,'system','2026-12-20 14:31:07','2026-12-20 14:31:07','2026-12-20 14:31:07'),(2,23,'cancellation_requested','cancellation_requested','Permintaan Pembatalan Diajukan','Permintaan pembatalan menunggu persetujuan admin.',NULL,NULL,'system','2026-12-20 14:31:32','2026-12-20 14:31:32','2026-12-20 14:31:32'),(3,23,'dibatalkan','cancelled','Pesanan Dibatalkan','Pesanan telah dibatalkan.',NULL,NULL,'system','2026-12-20 14:33:35','2026-12-20 14:33:35','2026-12-20 14:33:35'),(4,22,'cancellation_requested','cancellation_requested','Permintaan Pembatalan Diajukan','Permintaan pembatalan menunggu persetujuan admin.',NULL,NULL,'system','2026-12-20 14:36:23','2026-12-20 14:36:23','2026-12-20 14:36:23'),(5,22,'dibatalkan','cancelled','Pesanan Dibatalkan','Pesanan telah dibatalkan.',NULL,NULL,'system','2026-12-20 14:37:34','2026-12-20 14:37:34','2026-12-20 14:37:34');
/*!40000 ALTER TABLE `order_status_histories` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `orders`
--

DROP TABLE IF EXISTS `orders`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `orders` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `pelanggan_id` bigint unsigned DEFAULT NULL,
  `customer_id` bigint unsigned NOT NULL DEFAULT '1',
  `nama_penerima` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `alamat_penerima` text COLLATE utf8mb4_unicode_ci NOT NULL,
  `kurir_id` bigint unsigned NOT NULL,
  `payment_method_id` bigint unsigned NOT NULL,
  `subtotal` bigint unsigned NOT NULL,
  `ongkir` bigint unsigned NOT NULL,
  `total_harga` bigint unsigned NOT NULL,
  `status` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'menunggu_pembayaran',
  `cancellation_reason_code` varchar(40) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `cancellation_reason_other` text COLLATE utf8mb4_unicode_ci,
  `cancellation_previous_status` varchar(40) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `payment_status` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `tanggal_antar` date NOT NULL,
  `tanggal_pengantaran` date DEFAULT NULL,
  `slot_pengantaran` varchar(50) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `dikirim_at` timestamp NULL DEFAULT NULL,
  `packed_at` timestamp NULL DEFAULT NULL,
  `tracking_number` varchar(100) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `shipping_note` text COLLATE utf8mb4_unicode_ci,
  `tiba_at` timestamp NULL DEFAULT NULL,
  `selesai_at` timestamp NULL DEFAULT NULL,
  `created_at` timestamp NULL DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT NULL,
  `idempotency_key` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `idempotency_request_hash` varchar(64) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `latitude` decimal(10,7) DEFAULT NULL,
  `longitude` decimal(10,7) DEFAULT NULL,
  `accuracy` decimal(8,2) DEFAULT NULL,
  `deleted_at` timestamp NULL DEFAULT NULL,
  `cancellation_reason` text COLLATE utf8mb4_unicode_ci,
  `cancellation_requested_at` timestamp NULL DEFAULT NULL,
  `cancellation_admin_approved_at` timestamp NULL DEFAULT NULL,
  `cancellation_user_confirmed_at` timestamp NULL DEFAULT NULL,
  `stock_restored_at` timestamp NULL DEFAULT NULL,
  `cancellation_rejected_reason` text COLLATE utf8mb4_unicode_ci,
  `cancellation_rejected_by` varchar(20) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `cancellation_refund_status` varchar(30) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `cancellation_refunded_at` timestamp NULL DEFAULT NULL,
  `cancellation_history` json DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `orders_idempotency_key_unique` (`idempotency_key`),
  KEY `orders_kurir_id_foreign` (`kurir_id`),
  KEY `orders_payment_method_id_foreign` (`payment_method_id`),
  KEY `orders_customer_id_index` (`customer_id`),
  KEY `orders_pelanggan_id_foreign` (`pelanggan_id`),
  KEY `orders_customer_created_index` (`customer_id`,`created_at`),
  CONSTRAINT `orders_kurir_id_foreign` FOREIGN KEY (`kurir_id`) REFERENCES `couriers` (`id`) ON DELETE RESTRICT,
  CONSTRAINT `orders_payment_method_id_foreign` FOREIGN KEY (`payment_method_id`) REFERENCES `payment_methods` (`id`) ON DELETE RESTRICT,
  CONSTRAINT `orders_pelanggan_id_foreign` FOREIGN KEY (`pelanggan_id`) REFERENCES `users` (`id`) ON DELETE SET NULL
) ENGINE=InnoDB AUTO_INCREMENT=24 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `orders`
--

LOCK TABLES `orders` WRITE;
/*!40000 ALTER TABLE `orders` DISABLE KEYS */;
INSERT INTO `orders` VALUES (1,2,2,'Pelanggan Setia','Rumah - Jl. Melati No. 123, Jakarta Selatan',1,1,120,10000,10120,'selesai',NULL,NULL,NULL,'lunas','2026-11-09','2026-11-09',NULL,'2026-11-09 17:03:43',NULL,NULL,NULL,'2026-11-10 16:40:16','2026-11-10 16:40:16','2026-11-09 16:51:38','2026-12-20 14:34:32','checkout_1794243097039',NULL,NULL,NULL,NULL,'2026-12-20 14:34:32',NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL),(2,2,2,'Pelanggan Setia','sukun,disini gaisss',1,1,10000,10000,20000,'selesai',NULL,NULL,NULL,'lunas','2026-11-10','2026-11-10',NULL,'2026-11-10 12:37:22',NULL,NULL,NULL,'2026-11-10 12:51:54','2026-11-10 12:51:54','2026-11-10 12:34:42','2026-11-10 12:51:54','tm-1794314080478000-7ee160cc2d586744d4d43b87',NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL),(3,2,2,'Pelanggan Setia','mergan,Suku,Kota Malang',1,1,100000,10000,110000,'selesai',NULL,NULL,NULL,'lunas','2026-11-11','2026-11-11',NULL,'2026-11-11 00:29:50',NULL,NULL,NULL,'2026-11-11 00:30:27','2026-11-11 00:30:27','2026-11-11 00:28:40','2026-12-20 14:34:48','tm-1794356919350000-e23c114eec76874731d36c2c',NULL,NULL,NULL,NULL,'2026-12-20 14:34:48',NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL),(4,2,2,'Yudhistira E','Ir Rais 451',1,2,30000,10000,40000,'selesai',NULL,NULL,NULL,'lunas','2026-11-11','2026-11-11',NULL,'2026-11-11 01:10:39',NULL,NULL,NULL,'2026-11-11 01:11:27','2026-11-11 01:11:27','2026-11-11 01:08:35','2026-11-11 01:11:27','tm-1794359313471000-4e874162d4035690aea349f7',NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL),(5,2,2,'Pelanggan Setia','RW. 01, KEL. PISANGCANDI, Pisangcandi, Malang, Klojen, East Java, 65100, Indonesia',1,1,10000,10000,20000,'selesai',NULL,NULL,NULL,'lunas','2026-11-16','2026-11-16',NULL,'2026-11-16 14:25:16',NULL,NULL,NULL,'2026-11-16 14:25:54','2026-11-16 14:25:54','2026-11-16 14:24:13','2026-11-16 14:25:54','tm-1794839051859000-934356a28b50f4818cca4d4c',NULL,-7.9790278,112.6120505,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL),(6,2,2,'Pelanggan Setia','Jalan Raya Ngoro - Mojowarno, Kertorejo, Jombang, East Java, 61473, Indonesia',7,1,16000,6500,22500,'selesai',NULL,NULL,NULL,'lunas','2026-12-12','2026-12-12',NULL,'2026-12-12 03:46:04',NULL,NULL,NULL,'2026-12-12 03:46:35','2026-12-12 03:46:35','2026-12-12 03:45:22','2026-12-12 03:46:35','tm-1797047121132000-37c6287a3f751b506da2a62c',NULL,-7.6658980,112.2762030,141.00,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL),(7,2,2,'Pelanggan Setia','Kesamben, Jombang, East Java, 61473, Indonesia',1,1,4000,10000,14000,'menunggu_pembayaran',NULL,NULL,NULL,'belum_bayar','2026-12-12','2026-12-12',NULL,NULL,NULL,NULL,NULL,NULL,NULL,'2026-12-12 03:54:03','2026-12-12 03:54:03','tm-1797047641408000-6c8646bbc2740b66bf144358',NULL,-7.6563586,112.2607228,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL),(8,2,2,'Pelanggan Setia','Kertorejo, Jombang, East Java, 61473, Indonesia',5,1,4000,13000,17000,'menunggu_pembayaran',NULL,NULL,NULL,'belum_bayar','2026-12-13','2026-12-13',NULL,NULL,NULL,NULL,NULL,NULL,NULL,'2026-12-13 03:54:05','2026-12-13 03:54:05','tm-1797134043047000-da84639cf5a25ecd4fef4e0b',NULL,-7.6627385,112.2763563,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL),(14,2,2,'Pelanggan Setia','Jalan Raya Ngoro - Mojowarno, Kertorejo, Jombang, East Java, 61473, Indonesia',4,1,4000,15000,19000,'menunggu_pembayaran',NULL,NULL,NULL,'belum_bayar','2026-12-13','2026-12-13',NULL,NULL,NULL,NULL,NULL,NULL,NULL,'2026-12-13 05:51:34','2026-12-13 05:51:34','tm-1797141093406000-dd12cb732a55e59319e988f9',NULL,-7.6661380,112.2760010,212.00,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL),(15,2,2,'Pelanggan Setia','Jalan Sudanco Supriyadi, RW 03 Kel. Sukun, Sukun, Kota Malang, Sukun, East Java, 65148, Indonesia',4,1,4000,200000,204000,'dibayar',NULL,NULL,NULL,'lunas','2026-12-13','2026-12-13',NULL,NULL,NULL,NULL,NULL,NULL,NULL,'2026-12-13 11:11:43','2026-12-13 11:19:40','tm-1797160301581000-8257a0a976b1a0b5a5c69389',NULL,-7.9939560,112.6204226,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL),(16,2,2,'Pelanggan Setia','06, Kel Tanjungrejo, Kec Sukun, Kota Malang, Tanjungrejo, Malang, Klojen, East Java, 65147, Indonesia',4,2,4000,9000,13000,'menunggu_pembayaran',NULL,NULL,NULL,'belum_bayar','2026-12-13','2026-12-13',NULL,NULL,NULL,NULL,NULL,NULL,NULL,'2026-12-13 12:50:19','2026-12-13 12:50:19','tm-1797166217849000-f430bcfebc0f165048be677e',NULL,-7.9853317,112.6153807,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL),(17,2,2,'Pelanggan Setia','Gang 14, 05, Kel Tanjungrejo, Kec Sukun, Kota Malang, Tanjungrejo, Malang, Klojen, East Java, 65147, Indonesia',7,1,32700,6500,39200,'dibayar',NULL,NULL,NULL,'lunas','2026-12-16','2026-12-16',NULL,NULL,NULL,NULL,NULL,NULL,NULL,'2026-12-16 07:50:52','2026-12-16 07:55:26','tm-1797407449933000-201bbf00a0fbdc2d200a4d73',NULL,-7.9860583,112.6161912,149.00,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL),(18,2,2,'Pelanggan Setia','RS Tentara Dr. Soepraoen, 22, Jalan Sudanco Supriyadi, RW 02 Kel. Sukun, Sukun, Kota Malang, Malang, Klojen, East Java, 65139, Indonesia',5,1,32000,7000,39000,'menunggu_konfirmasi',NULL,NULL,NULL,'menunggu_verifikasi','2026-12-16','2026-12-16',NULL,NULL,NULL,NULL,NULL,NULL,NULL,'2026-12-16 08:19:03','2026-12-16 08:19:35','tm-1797409140793000-1ec110333c3f31a81c545dfe',NULL,-7.9891879,112.6208205,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL),(19,2,2,'Pelanggan Setia','RS Tentara Dr. Soepraoen, 22, Jalan Sudanco Supriyadi, RW 02 Kel. Sukun, Sukun, Kota Malang, Malang, Klojen, East Java, 65139, Indonesia',4,1,4000,9000,13000,'selesai',NULL,NULL,NULL,'lunas','2026-12-17','2026-12-17',NULL,'2026-12-17 05:55:17',NULL,NULL,NULL,'2026-12-17 05:55:50','2026-12-17 05:55:50','2026-12-17 05:54:06','2026-12-17 05:55:50','tm-1797486844595000-98f0d98ff94d895c73de238d',NULL,-7.9868589,112.6193743,62.00,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL),(20,2,2,'Pelanggan Setia','Jalan Tugu, RW. 08, KEL. KIDUL DALEM, KOTA MALANG, Kiduldalem, Klojen, East Java, 65119, Indonesia',1,1,55000,10000,65000,'selesai',NULL,NULL,NULL,'lunas','2026-12-17','2026-12-17',NULL,'2026-12-17 06:19:51',NULL,NULL,NULL,'2026-12-17 06:20:54','2026-12-17 06:20:54','2026-12-17 06:17:12','2026-12-17 06:20:54','tm-1797488228441000-c73cdfaf14742275d5360d80',NULL,-7.9774335,112.6338582,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL),(21,2,2,'Pelanggan Setia','630, Jalan Jupri, RW. 03, KEL. PISANGCANDI, Pisangcandi, Malang, Klojen, East Java, 65147, Indonesia',5,1,4000,7000,11000,'menunggu_konfirmasi',NULL,NULL,NULL,'menunggu_verifikasi','2026-12-20','2026-12-20',NULL,NULL,NULL,NULL,NULL,NULL,NULL,'2026-12-20 06:02:41','2026-12-20 06:03:06','tm-1797746558579000-b95fc46c2f0ca9a47484eb44','933fddb7a7ff873b1daa311098825ee72402ae29e3ee9707c9126399351b2d8a',-7.9839412,112.6132622,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL,NULL),(22,2,2,'Pelanggan Setia','Gang 14, 04, Kel Tanjungrejo, Kec Sukun, Kota Malang, Tanjungrejo, Malang, Klojen, East Java, 65147, Indonesia',7,1,8000,6500,14500,'dibatalkan','ubah_metode_pembayaran',NULL,'menunggu_pembayaran','belum_bayar','2026-12-20','2026-12-20',NULL,NULL,NULL,NULL,NULL,NULL,NULL,'2026-12-20 07:09:34','2026-12-20 14:37:41','tm-1797750571901000-92ebaa853d6807a94e3afd96','5de9bd024b546efa33b9617f0843a59b3ccd053f0d5fd6116dfd01e0352241b8',-7.9861750,112.6163420,212.00,'2026-12-20 14:37:41','Saya ingin mengubah metode pembayaran','2026-12-20 14:36:23','2026-12-20 14:36:42','2026-12-20 14:37:34','2026-12-20 14:37:34',NULL,NULL,'not_required',NULL,'[{\"at\": \"2026-12-20T21:36:23+07:00\", \"by\": \"user\", \"action\": \"requested\", \"reason\": \"Saya ingin mengubah metode pembayaran\", \"reason_code\": \"ubah_metode_pembayaran\", \"reason_label\": \"Saya ingin mengubah metode pembayaran\", \"reason_other\": null, \"previous_status\": \"menunggu_pembayaran\"}, {\"at\": \"2026-12-20T21:36:42+07:00\", \"by\": \"admin\", \"action\": \"approved\"}, {\"at\": \"2026-12-20T21:37:34+07:00\", \"by\": \"user\", \"action\": \"confirmed\", \"refund_status\": \"not_required\"}]'),(23,2,2,'Pelanggan Setia','03, Kel Tanjungrejo, Kec Sukun, Kota Malang, Tanjungrejo, Malang, Klojen, East Java, 65147, Indonesia',1,1,90000,10000,100000,'dibatalkan','harga_lebih_murah',NULL,'menunggu_pembayaran','belum_bayar','2026-12-20','2026-12-20',NULL,NULL,NULL,NULL,NULL,NULL,NULL,'2026-12-20 14:31:07','2026-12-20 14:33:43','tm-1797777064686000-c87d652ab63035d8ed542d67','3aa836fb6ab135a69ea825b1213b5cce42c7921b4510d2cdd38dd0b307806849',-7.9862637,112.6170844,103.00,'2026-12-20 14:33:43','Saya menemukan harga yang lebih murah','2026-12-20 14:31:32','2026-12-20 14:32:38','2026-12-20 14:33:35','2026-12-20 14:33:35',NULL,NULL,'not_required',NULL,'[{\"at\": \"2026-12-20T21:31:32+07:00\", \"by\": \"user\", \"action\": \"requested\", \"reason\": \"Saya menemukan harga yang lebih murah\", \"reason_code\": \"harga_lebih_murah\", \"reason_label\": \"Saya menemukan harga yang lebih murah\", \"reason_other\": null, \"previous_status\": \"menunggu_pembayaran\"}, {\"at\": \"2026-12-20T21:32:38+07:00\", \"by\": \"admin\", \"action\": \"approved\"}, {\"at\": \"2026-12-20T21:33:35+07:00\", \"by\": \"user\", \"action\": \"confirmed\", \"refund_status\": \"not_required\"}]');
/*!40000 ALTER TABLE `orders` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `password_reset_tokens`
--

DROP TABLE IF EXISTS `password_reset_tokens`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `password_reset_tokens` (
  `email` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `token` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `created_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`email`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `password_reset_tokens`
--

LOCK TABLES `password_reset_tokens` WRITE;
/*!40000 ALTER TABLE `password_reset_tokens` DISABLE KEYS */;
/*!40000 ALTER TABLE `password_reset_tokens` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `payment_methods`
--

DROP TABLE IF EXISTS `payment_methods`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `payment_methods` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `nama` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `deskripsi` text COLLATE utf8mb4_unicode_ci,
  `aktif` tinyint(1) NOT NULL DEFAULT '1',
  `created_at` timestamp NULL DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `payment_methods_nama_unique` (`nama`)
) ENGINE=InnoDB AUTO_INCREMENT=3 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `payment_methods`
--

LOCK TABLES `payment_methods` WRITE;
/*!40000 ALTER TABLE `payment_methods` DISABLE KEYS */;
INSERT INTO `payment_methods` VALUES (1,'Transfer Bank','Simulasi pembayaran melalui transfer bank.',1,'2026-11-09 16:41:19','2026-11-16 15:43:49'),(2,'Bayar di Tempat','Simulasi pembayaran saat pesanan diterima.',1,'2026-11-09 16:41:19','2026-11-16 15:43:49');
/*!40000 ALTER TABLE `payment_methods` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `payment_transactions`
--

DROP TABLE IF EXISTS `payment_transactions`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `payment_transactions` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `order_id` bigint unsigned NOT NULL,
  `provider` varchar(20) COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'midtrans',
  `midtrans_order_id` varchar(64) COLLATE utf8mb4_unicode_ci NOT NULL,
  `midtrans_transaction_id` varchar(100) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `bank` varchar(20) COLLATE utf8mb4_unicode_ci NOT NULL,
  `payment_type` varchar(20) COLLATE utf8mb4_unicode_ci NOT NULL,
  `status` varchar(20) COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'pending',
  `refund_status` varchar(30) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `refund_amount` bigint unsigned DEFAULT NULL,
  `refund_reason` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `refunded_at` datetime DEFAULT NULL,
  `refund_response` json DEFAULT NULL,
  `gross_amount` bigint unsigned NOT NULL,
  `va_number` varchar(50) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `bill_key` varchar(50) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `biller_code` varchar(50) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `fraud_status` varchar(30) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `transaction_time` datetime DEFAULT NULL,
  `expiry_time` datetime DEFAULT NULL,
  `paid_at` datetime DEFAULT NULL,
  `attempt` int unsigned NOT NULL DEFAULT '1',
  `failure_reason` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `raw_response` json DEFAULT NULL,
  `raw_notification` json DEFAULT NULL,
  `notification_hash` varchar(64) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `notification_count` int unsigned NOT NULL DEFAULT '0',
  `created_at` timestamp NULL DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `payment_transactions_midtrans_order_id_unique` (`midtrans_order_id`),
  KEY `payment_transactions_order_id_status_index` (`order_id`,`status`),
  KEY `payment_transactions_order_id_id_index` (`order_id`,`id`),
  CONSTRAINT `payment_transactions_order_id_foreign` FOREIGN KEY (`order_id`) REFERENCES `orders` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=12 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `payment_transactions`
--

LOCK TABLES `payment_transactions` WRITE;
/*!40000 ALTER TABLE `payment_transactions` DISABLE KEYS */;
INSERT INTO `payment_transactions` VALUES (6,14,'midtrans','TM-14-1-VXNPRM1T','7d726828-ba3f-4aad-8aef-6502ad11f677','bca','bank_transfer','pending',NULL,NULL,NULL,NULL,NULL,19000,'07139362375370684709848',NULL,NULL,'accept','2026-12-13 12:51:50','2026-12-14 12:51:50',NULL,1,NULL,'{\"currency\": \"IDR\", \"order_id\": \"TM-14-1-VXNPRM1T\", \"va_numbers\": [{\"bank\": \"bca\", \"va_number\": \"07139362375370684709848\"}], \"expiry_time\": \"2026-12-14 12:51:50\", \"merchant_id\": \"M948807139\", \"status_code\": \"201\", \"fraud_status\": \"accept\", \"gross_amount\": \"19000.00\", \"payment_type\": \"bank_transfer\", \"status_message\": \"Success, Bank Transfer transaction is created\", \"transaction_id\": \"7d726828-ba3f-4aad-8aef-6502ad11f677\", \"transaction_time\": \"2026-12-13 12:51:50\", \"transaction_status\": \"pending\"}',NULL,NULL,0,'2026-12-13 05:51:49','2026-12-13 05:51:49'),(7,15,'midtrans','TM-15-1-LTPCSCHR','4abee91f-705c-4b25-8f36-71f96c82db12','bni','bank_transfer','settlement',NULL,NULL,NULL,NULL,NULL,204000,'9880713968913228',NULL,NULL,'accept','2026-12-13 18:12:03','2026-12-14 18:12:03','2026-12-13 18:19:32',1,NULL,'{\"currency\": \"IDR\", \"order_id\": \"TM-15-1-LTPCSCHR\", \"va_numbers\": [{\"bank\": \"bni\", \"va_number\": \"9880713968913228\"}], \"expiry_time\": \"2026-12-14 18:12:03\", \"merchant_id\": \"M948807139\", \"status_code\": \"201\", \"fraud_status\": \"accept\", \"gross_amount\": \"204000.00\", \"payment_type\": \"bank_transfer\", \"status_message\": \"Success, Bank Transfer transaction is created\", \"transaction_id\": \"4abee91f-705c-4b25-8f36-71f96c82db12\", \"transaction_time\": \"2026-12-13 18:12:03\", \"transaction_status\": \"pending\"}',NULL,NULL,0,'2026-12-13 11:12:03','2026-12-13 11:19:40'),(8,17,'midtrans','TM-17-1-IVV8AMOA','c01fe256-b343-4352-8b3e-80f90d8a7a62','bca','bank_transfer','settlement',NULL,NULL,NULL,NULL,NULL,39200,'07139251989205851489631',NULL,NULL,'accept','2026-12-16 14:54:29','2026-12-17 14:54:29','2026-12-16 14:55:14',1,NULL,'{\"currency\": \"IDR\", \"order_id\": \"TM-17-1-IVV8AMOA\", \"va_numbers\": [{\"bank\": \"bca\", \"va_number\": \"07139251989205851489631\"}], \"expiry_time\": \"2026-12-17 14:54:29\", \"merchant_id\": \"M948807139\", \"status_code\": \"201\", \"fraud_status\": \"accept\", \"gross_amount\": \"39200.00\", \"payment_type\": \"bank_transfer\", \"status_message\": \"Success, Bank Transfer transaction is created\", \"transaction_id\": \"c01fe256-b343-4352-8b3e-80f90d8a7a62\", \"transaction_time\": \"2026-12-16 14:54:29\", \"transaction_status\": \"pending\"}',NULL,NULL,0,'2026-12-16 07:54:30','2026-12-16 07:55:26'),(9,19,'midtrans','TM-19-1-VQH52VYF','e57e1125-c756-4e5d-aac4-00d41da61015','bca','bank_transfer','settlement',NULL,NULL,NULL,NULL,NULL,13000,'07139240686273087298513',NULL,NULL,'accept','2026-12-17 12:54:19','2026-12-18 12:54:19','2026-12-17 12:54:29',1,NULL,'{\"currency\": \"IDR\", \"order_id\": \"TM-19-1-VQH52VYF\", \"va_numbers\": [{\"bank\": \"bca\", \"va_number\": \"07139240686273087298513\"}], \"expiry_time\": \"2026-12-18 12:54:19\", \"merchant_id\": \"M948807139\", \"status_code\": \"201\", \"fraud_status\": \"accept\", \"gross_amount\": \"13000.00\", \"payment_type\": \"bank_transfer\", \"status_message\": \"Success, Bank Transfer transaction is created\", \"transaction_id\": \"e57e1125-c756-4e5d-aac4-00d41da61015\", \"transaction_time\": \"2026-12-17 12:54:19\", \"transaction_status\": \"pending\"}',NULL,NULL,0,'2026-12-17 05:54:20','2026-12-17 05:54:36'),(10,20,'midtrans','TM-20-1-NXBGUPYN','499e1de3-ad75-40a3-b485-cd8e7f928926','bca','bank_transfer','settlement',NULL,NULL,NULL,NULL,NULL,65000,'07139331000863112657467',NULL,NULL,'accept','2026-12-17 13:17:41','2026-12-18 13:17:41','2026-12-17 13:18:11',1,NULL,'{\"currency\": \"IDR\", \"order_id\": \"TM-20-1-NXBGUPYN\", \"va_numbers\": [{\"bank\": \"bca\", \"va_number\": \"07139331000863112657467\"}], \"expiry_time\": \"2026-12-18 13:17:41\", \"merchant_id\": \"M948807139\", \"status_code\": \"201\", \"fraud_status\": \"accept\", \"gross_amount\": \"65000.00\", \"payment_type\": \"bank_transfer\", \"status_message\": \"Success, Bank Transfer transaction is created\", \"transaction_id\": \"499e1de3-ad75-40a3-b485-cd8e7f928926\", \"transaction_time\": \"2026-12-17 13:17:41\", \"transaction_status\": \"pending\"}',NULL,NULL,0,'2026-12-17 06:17:41','2026-12-17 06:18:25'),(11,22,'midtrans','TM-22-1-ZKDTJKKI','bb27ba4b-0afd-4a43-932f-0e4d7b539d3f','qris','qris','pending',NULL,NULL,NULL,NULL,NULL,14500,NULL,NULL,NULL,'accept','2026-12-20 14:29:22','2026-12-21 14:29:22',NULL,1,NULL,'{\"actions\": [{\"url\": \"https://api.sandbox.midtrans.com/v2/qris/bb27ba4b-0afd-4a43-932f-0e4d7b539d3f/qr-code\", \"name\": \"generate-qr-code\", \"method\": \"GET\"}, {\"url\": \"https://merchants-app.sbx.midtrans.com/v4/qris/gopay/A120261220072922ROluFLARNaID/qr-code\", \"name\": \"generate-qr-code-v2\", \"method\": \"GET\"}], \"acquirer\": \"gopay\", \"currency\": \"IDR\", \"order_id\": \"TM-22-1-ZKDTJKKI\", \"qr_string\": \"00020101021226620014COM.GO-JEK.WWW011993600914394880713990210M9488071390303UKE51440014ID.CO.QRIS.WWW0215AID2091616958310303UKE5204303253033605405145005802ID5904babi6007SUMBAWA61058431862395028A120261220072922ROluFLARNaID0703A0163047975\", \"expiry_time\": \"2026-12-21 14:29:22\", \"merchant_id\": \"M948807139\", \"status_code\": \"201\", \"fraud_status\": \"accept\", \"gross_amount\": \"14500.00\", \"payment_type\": \"qris\", \"status_message\": \"Qris transaction is created\", \"transaction_id\": \"bb27ba4b-0afd-4a43-932f-0e4d7b539d3f\", \"transaction_time\": \"2026-12-20 14:29:22\", \"transaction_status\": \"pending\"}',NULL,NULL,0,'2026-12-20 07:29:22','2026-12-20 07:29:22');
/*!40000 ALTER TABLE `payment_transactions` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `personal_access_tokens`
--

DROP TABLE IF EXISTS `personal_access_tokens`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `personal_access_tokens` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `tokenable_type` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `tokenable_id` bigint unsigned NOT NULL,
  `name` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `token` varchar(64) COLLATE utf8mb4_unicode_ci NOT NULL,
  `abilities` text COLLATE utf8mb4_unicode_ci,
  `last_used_at` timestamp NULL DEFAULT NULL,
  `expires_at` timestamp NULL DEFAULT NULL,
  `created_at` timestamp NULL DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `personal_access_tokens_token_unique` (`token`),
  KEY `personal_access_tokens_tokenable_type_tokenable_id_index` (`tokenable_type`,`tokenable_id`),
  KEY `personal_access_tokens_expires_at_index` (`expires_at`)
) ENGINE=InnoDB AUTO_INCREMENT=9 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `personal_access_tokens`
--

LOCK TABLES `personal_access_tokens` WRITE;
/*!40000 ALTER TABLE `personal_access_tokens` DISABLE KEYS */;
/*!40000 ALTER TABLE `personal_access_tokens` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `product_images`
--

DROP TABLE IF EXISTS `product_images`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `product_images` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `product_id` bigint unsigned NOT NULL,
  `gambar` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `is_thumbnail` tinyint(1) NOT NULL DEFAULT '0',
  `sort_order` tinyint unsigned NOT NULL DEFAULT '0',
  `created_at` timestamp NULL DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `product_images_product_id_index` (`product_id`),
  KEY `product_images_product_id_is_thumbnail_index` (`product_id`,`is_thumbnail`),
  CONSTRAINT `product_images_product_id_foreign` FOREIGN KEY (`product_id`) REFERENCES `products` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `product_images`
--

LOCK TABLES `product_images` WRITE;
/*!40000 ALTER TABLE `product_images` DISABLE KEYS */;
/*!40000 ALTER TABLE `product_images` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `product_ratings`
--

DROP TABLE IF EXISTS `product_ratings`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `product_ratings` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `product_id` bigint unsigned NOT NULL,
  `user_id` bigint unsigned NOT NULL,
  `rating` tinyint unsigned NOT NULL,
  `ulasan` text COLLATE utf8mb4_unicode_ci,
  `created_at` timestamp NULL DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `product_ratings_product_id_user_id_unique` (`product_id`,`user_id`),
  KEY `product_ratings_user_id_foreign` (`user_id`),
  CONSTRAINT `product_ratings_product_id_foreign` FOREIGN KEY (`product_id`) REFERENCES `products` (`id`) ON DELETE CASCADE,
  CONSTRAINT `product_ratings_user_id_foreign` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB AUTO_INCREMENT=2 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `product_ratings`
--

LOCK TABLES `product_ratings` WRITE;
/*!40000 ALTER TABLE `product_ratings` DISABLE KEYS */;
INSERT INTO `product_ratings` VALUES (1,18,2,5,'hai','2026-12-20 07:47:53','2026-12-20 07:47:53');
/*!40000 ALTER TABLE `product_ratings` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `products`
--

DROP TABLE IF EXISTS `products`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `products` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `nama` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `harga` bigint unsigned NOT NULL,
  `kategori` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `stok` int unsigned NOT NULL DEFAULT '0',
  `tersedia` tinyint(1) NOT NULL DEFAULT '1',
  `deskripsi` text COLLATE utf8mb4_unicode_ci,
  `satuan_jual` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `berat_gram` int unsigned DEFAULT NULL,
  `gambar` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `mudah_rusak` tinyint(1) NOT NULL DEFAULT '0',
  `created_at` timestamp NULL DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT NULL,
  `category_id` bigint unsigned DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `products_category_id_foreign` (`category_id`),
  KEY `products_kategori_index` (`kategori`),
  CONSTRAINT `products_category_id_foreign` FOREIGN KEY (`category_id`) REFERENCES `categories` (`id`) ON DELETE SET NULL
) ENGINE=InnoDB AUTO_INCREMENT=40 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `products`
--

LOCK TABLES `products` WRITE;
/*!40000 ALTER TABLE `products` DISABLE KEYS */;
INSERT INTO `products` VALUES (4,'Kangkung',4000,'Sayuran Segar',27,1,'Kangkung segar untuk tumisan dan sayur berkuah.','ikat',250,'categories/sayuranSegar/sayuran.jpg',1,'2026-11-10 01:28:33','2026-12-20 14:37:34',8),(5,'Wortel',12000,'Sayuran Segar',24,1,'Wortel segar dengan rasa manis alami.','kg',1000,'products/jQS0GGgcWELLwmkCU2wfLZVziB5TTclNK4uZVqhw.jpg',0,'2026-11-10 01:28:33','2026-12-12 03:45:22',8),(6,'Tomat',28000,'Sayuran Segar',6,1,'Produk segar dari petani','kg',1000,'categories/sayuranSegar/tomatSegar.jpeg',0,'2026-11-10 01:28:33','2026-11-16 15:28:55',8),(7,'Bawang Merah',32000,'Bumbu Dapur',21,1,'Bawang merah pilihan untuk bumbu masakan.','kg',1000,'categories/kebutuhanDapur/bawangMerah.jpeg',0,'2026-11-10 01:28:33','2026-12-16 08:19:03',15),(8,'Beras',21000,'Kebutuhan Dapur',10,1,'Produk segar dari petani','kg',1000,'categories/kebutuhanDapur/beras.jpeg',0,'2026-11-10 01:28:33','2026-11-16 15:26:34',9),(10,'Cabai Rawit',10000,'Kebutuhan Dapur',10,1,'Produk segar dari petani','kg',1000,'categories/kebutuhanDapur/cabai_rawit.jpg',0,'2026-11-10 01:28:33','2026-11-10 01:28:33',NULL),(11,'Garam',10000,'Kebutuhan Dapur',10,1,'Produk segar dari petani','kg',1000,'categories/kebutuhanDapur/garam.jpeg',0,'2026-11-10 01:28:33','2026-11-10 01:28:33',NULL),(12,'Minyak Sawit',32700,'Kebutuhan Dapur',9,1,'Produk segar dari petani','Liter',950,'categories/kebutuhanDapur/minyakSawit.jpeg',0,'2026-11-10 01:28:33','2026-12-16 07:50:52',9),(13,'Telur Ayam',32000,'Kebutuhan Dapur',10,1,'Produk segar dari petani','kg',1000,'categories/kebutuhanDapur/telurAyam.jpeg',1,'2026-11-10 01:28:33','2026-11-16 15:21:35',9),(14,'Tepung Terigu',15000,'Kebutuhan Dapur',10,1,'Produk segar dari petani','kg',1000,'categories/kebutuhanDapur/tepungTerigu.jpeg',0,'2026-11-10 01:28:33','2026-11-16 15:22:28',9),(16,'Bibit Cabai',10000,'Kebutuhan Tani',10,1,'Produk segar dari petani','kg',1000,'categories/kebutuhanTani/bibitCabai.jpeg',0,'2026-11-10 01:28:33','2026-11-10 01:28:33',NULL),(17,'Pupuk',10000,'Kebutuhan Tani',2,0,'Produk segar dari petani','kg',1000,'categories/kebutuhanTani/pupuk.jpeg',0,'2026-11-10 01:28:33','2026-11-16 12:01:44',10),(18,'Bayam Hijau',5000,'Sayuran Segar',38,1,'Bayam hijau segar, cocok untuk sayur bening.','ikat',250,'products/7RGwtGp8hU5pkUmz19obcKCUnn4Dh8fwqc4OSObh.jpg',1,'2026-11-11 00:16:39','2026-12-17 06:17:12',8),(26,'Cabai Rawit Merah',45000,'Bumbu Dapur',14,1,'Cabai rawit merah segar dengan rasa pedas.','kg',1000,'products/LjqymlDRlhrzxAxKha3FoaEOYfvCABS3rKC345DI.jpg',1,'2026-11-11 00:16:39','2026-12-20 14:33:35',15),(27,'Bawang Putih',30000,'Bumbu Dapur',24,1,'Bawang putih kering untuk kebutuhan dapur.','kg',1000,'products/FmhM8Py1jvhPYsn9jzGbf8WszVccc7LpSKRIucQu.webp',0,'2026-11-11 00:16:39','2026-11-16 15:23:43',15),(31,'Tomat Merah',10000,'Sayuran Segar',30,1,'Tomat merah matang untuk masakan dan sambal.','kg',1000,NULL,1,'2026-11-16 15:43:49','2026-11-16 15:43:49',8),(32,'Pisang Ambon',18000,'Buah Segar',20,1,'Pisang Ambon matang dengan rasa manis.','sisir',1000,NULL,1,'2026-11-16 15:43:49','2026-11-16 15:43:49',13),(33,'Jeruk Manis',16000,'Buah Segar',30,1,'Jeruk manis segar dan kaya vitamin C.','kg',1000,NULL,1,'2026-11-16 15:43:49','2026-11-16 15:43:49',13),(34,'Mangga Harum Manis',22000,'Buah Segar',18,1,'Mangga harum manis dengan daging buah lembut.','kg',1000,NULL,1,'2026-11-16 15:43:49','2026-11-16 15:43:49',13),(35,'Kentang Dieng',17000,'Umbi',28,1,'Kentang pilihan untuk aneka hidangan.','kg',1000,NULL,0,'2026-11-16 15:43:49','2026-11-16 15:43:49',14),(36,'Singkong',8000,'Umbi',25,1,'Singkong segar untuk direbus atau diolah.','kg',1000,NULL,0,'2026-11-16 15:43:49','2026-11-16 15:43:49',14),(37,'Beras Pandan Wangi',68000,'Biji-Bijian',40,1,'Beras pandan wangi pulen dengan aroma harum.','kg',1000,NULL,0,'2026-11-16 15:43:49','2026-11-16 15:43:49',16),(38,'Jagung Pipil',14000,'Biji-Bijian',30,1,'Jagung pipil kering untuk bahan pangan dan pakan.','kg',1000,NULL,0,'2026-11-16 15:43:49','2026-11-16 15:43:49',16),(39,'Pupuk Kompos Organik',15000,'Hasil Tani Lainnya',50,1,'Pupuk kompos organik untuk membantu menyuburkan tanah.','kg',1000,NULL,0,'2026-11-16 15:43:49','2026-11-16 15:43:49',17);
/*!40000 ALTER TABLE `products` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `sessions`
--

DROP TABLE IF EXISTS `sessions`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `sessions` (
  `id` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `user_id` bigint unsigned DEFAULT NULL,
  `ip_address` varchar(45) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `user_agent` text COLLATE utf8mb4_unicode_ci,
  `payload` longtext COLLATE utf8mb4_unicode_ci NOT NULL,
  `last_activity` int NOT NULL,
  PRIMARY KEY (`id`),
  KEY `sessions_user_id_index` (`user_id`),
  KEY `sessions_last_activity_index` (`last_activity`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `sessions`
--

LOCK TABLES `sessions` WRITE;
/*!40000 ALTER TABLE `sessions` DISABLE KEYS */;
INSERT INTO `sessions` VALUES ('1B5OeTRFUYuOuXvqQ7nHDSHNvCO66iXa9o0IRIFO',1,'127.0.0.1','Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Code/1.151.1 Chrome/150.0.7871.250 Electron/43.8.13 Safari/537.36','eyJfdG9rZW4iOiJqcE5VMldrSk9xV1JpN2p5SUtQODM2Q1dHTlVpVXN3elNvY1RSbXdTIiwiZmlsYW1lbnQiOnsibm90aWZpY2F0aW9ucyI6eyJtYWlsYm94IjoicFNlZ1M1aHRWbEN2eUlyTXFiNVJPUzdqZFNaeU5Udmx3R1lqZ0E3VyJ9LCJ0YWJsZXMiOnsiZTVhMzYwOTA4MTJkNjEwZjA5NjI1NWI5MGJjNDhkOTBhM2JjYzk4ODVjYmEzYzZmYzU0MjBmY2RmMTdhM2Y3NiI6eyJjb2x1bW5zIjpbeyJ0eXBlIjoiY29sdW1uIiwibmFtZSI6ImlkIiwibGFiZWwiOiJOby4gUGVzYW5hbiIsImlzSGlkZGVuIjpmYWxzZSwiaXNUb2dnbGVkIjp0cnVlLCJpc1RvZ2dsZWFibGUiOmZhbHNlLCJpc1RvZ2dsZWRIaWRkZW5CeURlZmF1bHQiOm51bGx9LHsidHlwZSI6ImNvbHVtbiIsIm5hbWUiOiJuYW1hX3BlbmVyaW1hIiwibGFiZWwiOiJQZW5lcmltYSIsImlzSGlkZGVuIjpmYWxzZSwiaXNUb2dnbGVkIjp0cnVlLCJpc1RvZ2dsZWFibGUiOmZhbHNlLCJpc1RvZ2dsZWRIaWRkZW5CeURlZmF1bHQiOm51bGx9LHsidHlwZSI6ImNvbHVtbiIsIm5hbWUiOiJ0b3RhbF9oYXJnYSIsImxhYmVsIjoiVG90YWwgQmVsYW5qYSIsImlzSGlkZGVuIjpmYWxzZSwiaXNUb2dnbGVkIjp0cnVlLCJpc1RvZ2dsZWFibGUiOmZhbHNlLCJpc1RvZ2dsZWRIaWRkZW5CeURlZmF1bHQiOm51bGx9LHsidHlwZSI6ImNvbHVtbiIsIm5hbWUiOiJzdGF0dXMiLCJsYWJlbCI6IlN0YXR1cyIsImlzSGlkZGVuIjpmYWxzZSwiaXNUb2dnbGVkIjp0cnVlLCJpc1RvZ2dsZWFibGUiOmZhbHNlLCJpc1RvZ2dsZWRIaWRkZW5CeURlZmF1bHQiOm51bGx9LHsidHlwZSI6ImNvbHVtbiIsIm5hbWUiOiJjcmVhdGVkX2F0IiwibGFiZWwiOiJXYWt0dSBQZXNhbiIsImlzSGlkZGVuIjpmYWxzZSwiaXNUb2dnbGVkIjp0cnVlLCJpc1RvZ2dsZWFibGUiOmZhbHNlLCJpc1RvZ2dsZWRIaWRkZW5CeURlZmF1bHQiOm51bGx9XX0sIjkwMzc5N2EyMjBiZmUxMmQ2YmFmNGRiNzg1ZmE3ZGUyMjg0NzE2ODA1OTdlOWU4Zjk1OTk2ZjkxODFkOTA5ZDUiOnsiY29sdW1ucyI6W3sidHlwZSI6ImNvbHVtbiIsIm5hbWUiOiJpZCIsImxhYmVsIjoiSWQiLCJpc0hpZGRlbiI6ZmFsc2UsImlzVG9nZ2xlZCI6dHJ1ZSwiaXNUb2dnbGVhYmxlIjpmYWxzZSwiaXNUb2dnbGVkSGlkZGVuQnlEZWZhdWx0IjpudWxsfSx7InR5cGUiOiJjb2x1bW4iLCJuYW1lIjoibmFtYSIsImxhYmVsIjoiTmFtYSBLdXJpciIsImlzSGlkZGVuIjpmYWxzZSwiaXNUb2dnbGVkIjp0cnVlLCJpc1RvZ2dsZWFibGUiOmZhbHNlLCJpc1RvZ2dsZWRIaWRkZW5CeURlZmF1bHQiOm51bGx9LHsidHlwZSI6ImNvbHVtbiIsIm5hbWUiOiJrb2RlIiwibGFiZWwiOiJLb2RlIFJhamFPbmdraXIiLCJpc0hpZGRlbiI6ZmFsc2UsImlzVG9nZ2xlZCI6dHJ1ZSwiaXNUb2dnbGVhYmxlIjpmYWxzZSwiaXNUb2dnbGVkSGlkZGVuQnlEZWZhdWx0IjpudWxsfSx7InR5cGUiOiJjb2x1bW4iLCJuYW1lIjoidGlwZSIsImxhYmVsIjoiSmVuaXMiLCJpc0hpZGRlbiI6ZmFsc2UsImlzVG9nZ2xlZCI6dHJ1ZSwiaXNUb2dnbGVhYmxlIjpmYWxzZSwiaXNUb2dnbGVkSGlkZGVuQnlEZWZhdWx0IjpudWxsfSx7InR5cGUiOiJjb2x1bW4iLCJuYW1lIjoidGFyaWYiLCJsYWJlbCI6IlRhcmlmIiwiaXNIaWRkZW4iOmZhbHNlLCJpc1RvZ2dsZWQiOnRydWUsImlzVG9nZ2xlYWJsZSI6ZmFsc2UsImlzVG9nZ2xlZEhpZGRlbkJ5RGVmYXVsdCI6bnVsbH0seyJ0eXBlIjoiY29sdW1uIiwibmFtZSI6ImFrdGlmIiwibGFiZWwiOiJTdGF0dXMgQWt0aWYiLCJpc0hpZGRlbiI6ZmFsc2UsImlzVG9nZ2xlZCI6dHJ1ZSwiaXNUb2dnbGVhYmxlIjpmYWxzZSwiaXNUb2dnbGVkSGlkZGVuQnlEZWZhdWx0IjpudWxsfSx7InR5cGUiOiJjb2x1bW4iLCJuYW1lIjoiY3JlYXRlZF9hdCIsImxhYmVsIjoiRGlidWF0IiwiaXNIaWRkZW4iOmZhbHNlLCJpc1RvZ2dsZWQiOmZhbHNlLCJpc1RvZ2dsZWFibGUiOnRydWUsImlzVG9nZ2xlZEhpZGRlbkJ5RGVmYXVsdCI6dHJ1ZX1dfSwiZTliZjJjYTMzZWQ1N2M3OTY1NTJkM2Y0ZTVhNWI5MTdlNDM4ZTQ2ZTc0Y2Y5YTQxYzU0NDU2ZWUzNWUzM2Y1OCI6eyJjb2x1bW5zIjpbeyJ0eXBlIjoiY29sdW1uIiwibmFtZSI6ImlkIiwibGFiZWwiOiJJZCIsImlzSGlkZGVuIjpmYWxzZSwiaXNUb2dnbGVkIjp0cnVlLCJpc1RvZ2dsZWFibGUiOmZhbHNlLCJpc1RvZ2dsZWRIaWRkZW5CeURlZmF1bHQiOm51bGx9LHsidHlwZSI6ImNvbHVtbiIsIm5hbWUiOiJuYW1hIiwibGFiZWwiOiJOYW1hIE1ldG9kZSIsImlzSGlkZGVuIjpmYWxzZSwiaXNUb2dnbGVkIjp0cnVlLCJpc1RvZ2dsZWFibGUiOmZhbHNlLCJpc1RvZ2dsZWRIaWRkZW5CeURlZmF1bHQiOm51bGx9LHsidHlwZSI6ImNvbHVtbiIsIm5hbWUiOiJkZXNrcmlwc2kiLCJsYWJlbCI6IkRlc2tyaXBzaSIsImlzSGlkZGVuIjpmYWxzZSwiaXNUb2dnbGVkIjp0cnVlLCJpc1RvZ2dsZWFibGUiOmZhbHNlLCJpc1RvZ2dsZWRIaWRkZW5CeURlZmF1bHQiOm51bGx9LHsidHlwZSI6ImNvbHVtbiIsIm5hbWUiOiJha3RpZiIsImxhYmVsIjoiU3RhdHVzIEFrdGlmIiwiaXNIaWRkZW4iOmZhbHNlLCJpc1RvZ2dsZWQiOnRydWUsImlzVG9nZ2xlYWJsZSI6ZmFsc2UsImlzVG9nZ2xlZEhpZGRlbkJ5RGVmYXVsdCI6bnVsbH0seyJ0eXBlIjoiY29sdW1uIiwibmFtZSI6ImNyZWF0ZWRfYXQiLCJsYWJlbCI6IkRpYnVhdCIsImlzSGlkZGVuIjpmYWxzZSwiaXNUb2dnbGVkIjpmYWxzZSwiaXNUb2dnbGVhYmxlIjp0cnVlLCJpc1RvZ2dsZWRIaWRkZW5CeURlZmF1bHQiOnRydWV9XX0sIjI3NjQ4M2VhYTYwMjhlMTQ2YTMyMjRiZGUxODE0NjFmYzcxM2M1NTFmZGNiOGM4NDZmMWY4YmE2ZTQ2MDllOTgiOnsiY29sdW1ucyI6W3sidHlwZSI6ImNvbHVtbiIsIm5hbWUiOiJpZCIsImxhYmVsIjoiSWQiLCJpc0hpZGRlbiI6ZmFsc2UsImlzVG9nZ2xlZCI6dHJ1ZSwiaXNUb2dnbGVhYmxlIjpmYWxzZSwiaXNUb2dnbGVkSGlkZGVuQnlEZWZhdWx0IjpudWxsfSx7InR5cGUiOiJjb2x1bW4iLCJuYW1lIjoibmFtZSIsImxhYmVsIjoiTmFtYSIsImlzSGlkZGVuIjpmYWxzZSwiaXNUb2dnbGVkIjp0cnVlLCJpc1RvZ2dsZWFibGUiOmZhbHNlLCJpc1RvZ2dsZWRIaWRkZW5CeURlZmF1bHQiOm51bGx9LHsidHlwZSI6ImNvbHVtbiIsIm5hbWUiOiJlbWFpbCIsImxhYmVsIjoiRW1haWwiLCJpc0hpZGRlbiI6ZmFsc2UsImlzVG9nZ2xlZCI6dHJ1ZSwiaXNUb2dnbGVhYmxlIjpmYWxzZSwiaXNUb2dnbGVkSGlkZGVuQnlEZWZhdWx0IjpudWxsfSx7InR5cGUiOiJjb2x1bW4iLCJuYW1lIjoiY3JlYXRlZF9hdCIsImxhYmVsIjoiRGlidWF0IFBhZGEiLCJpc0hpZGRlbiI6ZmFsc2UsImlzVG9nZ2xlZCI6dHJ1ZSwiaXNUb2dnbGVhYmxlIjpmYWxzZSwiaXNUb2dnbGVkSGlkZGVuQnlEZWZhdWx0IjpudWxsfV19fX0sIl9wcmV2aW91cyI6eyJ1cmwiOiJodHRwOlwvXC8xMjcuMC4wLjE6ODAwMFwvYWRtaW5cL2NvdXJpZXJzIiwicm91dGUiOiJmaWxhbWVudC5hZG1pbi5yZXNvdXJjZXMuY291cmllcnMuaW5kZXgifSwiX2ZsYXNoIjp7Im9sZCI6W10sIm5ldyI6W119LCJsb2dpbl93ZWJfNTliYTM2YWRkYzJiMmY5NDAxNTgwZjAxNGM3ZjU4ZWE0ZTMwOTg5ZCI6MSwicGFzc3dvcmRfaGFzaF93ZWIiOiJhODllM2IwNzRmMWYxYzVhZmM5Y2E2ODFiOGZiNjdlN2I0ZGE4MmM3NTNkYTk5OGRjMzVmNjdlMjFmYzEyMTE1In0=',1797859399);
/*!40000 ALTER TABLE `sessions` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `users`
--

DROP TABLE IF EXISTS `users`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `users` (
  `id` bigint unsigned NOT NULL AUTO_INCREMENT,
  `name` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `email` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `email_verified_at` timestamp NULL DEFAULT NULL,
  `password` varchar(255) COLLATE utf8mb4_unicode_ci NOT NULL,
  `remember_token` varchar(100) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  `created_at` timestamp NULL DEFAULT NULL,
  `updated_at` timestamp NULL DEFAULT NULL,
  `is_admin` tinyint(1) NOT NULL DEFAULT '0',
  `role` varchar(32) COLLATE utf8mb4_unicode_ci NOT NULL DEFAULT 'customer',
  `avatar` varchar(255) COLLATE utf8mb4_unicode_ci DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `users_email_unique` (`email`)
) ENGINE=InnoDB AUTO_INCREMENT=8 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `users`
--

LOCK TABLES `users` WRITE;
/*!40000 ALTER TABLE `users` DISABLE KEYS */;
INSERT INTO `users` VALUES (1,'Admin TokoTani','admin@tokotani.com',NULL,'$2y$12$S42bOG.wKZGWpneJVn.bdOghiBc0Kjf9JINiHAzHNwHEEnvKsc5Oa',NULL,'2026-11-09 16:43:57','2026-11-09 16:43:57',0,'admin',NULL),(2,'Pelanggan Setia','user@tokotani.com',NULL,'$2y$12$HbaOjE6Uk.8WHjVYcw3Tiern3A0skKXvqa8WVItD566.vlEn66WPu',NULL,'2026-11-09 16:43:57','2026-11-10 12:27:56',0,'user',NULL),(3,'user4','user4@tokotani.com',NULL,'$2y$12$VjBXjCmwhY0WkwjgXsJeG.hS1ggnw1xnqVpS0fBPIjGeqPLhkLdBq',NULL,'2026-11-10 08:09:03','2026-11-10 08:09:03',0,'customer',NULL),(4,'Admin TaniMart','admin@tokotani.test',NULL,'$2y$12$dvWqStQljFTBmHIVy/5MqOp1gIl02OGdKYynIhrALZsgRIs6cxRcW',NULL,'2026-11-11 00:14:42','2026-11-11 00:14:42',0,'admin',NULL),(5,'Pelanggan TaniMart','user@tokotani.test',NULL,'$2y$12$jmgH5lToxMxzDxLXE7nwruhzYECRx8f1nID3EP4pdgoZgI4wERxDK',NULL,'2026-11-11 00:14:43','2026-11-11 00:14:43',0,'customer',NULL),(6,'Pelanggan Postman','postman+1794829702317@tokotani.test',NULL,'$2y$12$nxJToylaM0/teyiHlUX3deOYaj/sfkV2.d6BqhbD3dp7DNpFC53f2',NULL,'2026-11-16 11:47:17','2026-11-16 11:47:17',0,'customer',NULL),(7,'Pelanggan Postman','postman+1794843930486@tokotani.test',NULL,'$2y$12$YZX95ZBKw42B0pcqXA1T9OpIdIeU6.sE7/Twb012X7lilWBhREn.C',NULL,'2026-11-16 15:45:17','2026-11-16 15:45:17',0,'customer',NULL);
/*!40000 ALTER TABLE `users` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Dumping routines for database 'tokotani'
--
/*!40103 SET TIME_ZONE=@OLD_TIME_ZONE */;

/*!40101 SET SQL_MODE=@OLD_SQL_MODE */;
/*!40014 SET FOREIGN_KEY_CHECKS=@OLD_FOREIGN_KEY_CHECKS */;
/*!40014 SET UNIQUE_CHECKS=@OLD_UNIQUE_CHECKS */;
/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */;
/*!40111 SET SQL_NOTES=@OLD_SQL_NOTES */;

-- Dump completed on 2026-12-21 23:21:10
