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
-- Dumping data for table `categories`
--

LOCK TABLES `categories` WRITE;
/*!40000 ALTER TABLE `categories` DISABLE KEYS */;
INSERT INTO `categories` (`id`, `nama_kategori`, `gambar`, `created_at`, `updated_at`) VALUES (8,'Sayuran Segar','categories/sayuranSegar/sayuran.jpg','2026-11-10 01:28:33','2026-11-16 15:43:49'),(9,'Kebutuhan Dapur','categories/kebutuhanDapur/cabai_rawit.jpg','2026-11-10 01:28:33','2026-11-10 01:28:33'),(10,'Kebutuhan Tani','categories/kebutuhanTani/pupuk.jpeg','2026-11-10 01:28:33','2026-11-10 01:28:33'),(11,'buah-buahan',NULL,'2026-11-10 15:34:34','2026-11-10 15:34:34'),(13,'Buah Segar','categories/kebutuhanDapur/buah.jpeg','2026-11-11 00:16:39','2026-11-16 15:43:49'),(14,'Umbi','categories/sayuranSegar/kentang.jpeg','2026-11-11 00:16:39','2026-11-16 15:43:49'),(15,'Bumbu Dapur','categories/kebutuhanDapur/cabai_rawit.jpg','2026-11-11 00:16:39','2026-11-16 15:43:49'),(16,'Biji-Bijian','categories/kebutuhanDapur/beras.jpeg','2026-11-11 00:16:39','2026-11-16 15:43:49'),(17,'Hasil Tani Lainnya','categories/kebutuhanTani/pupuk.jpeg','2026-11-11 00:16:39','2026-11-16 15:43:49');
/*!40000 ALTER TABLE `categories` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Dumping data for table `products`
--

LOCK TABLES `products` WRITE;
/*!40000 ALTER TABLE `products` DISABLE KEYS */;
INSERT INTO `products` (`id`, `nama`, `harga`, `kategori`, `stok`, `tersedia`, `deskripsi`, `satuan_jual`, `berat_gram`, `gambar`, `image_path`, `mudah_rusak`, `created_at`, `updated_at`, `category_id`) VALUES (4,'Kangkung',4000,'Sayuran Segar',27,1,'Kangkung segar untuk tumisan dan sayur berkuah.','ikat',250,'categories/sayuranSegar/sayuran.jpg',NULL,1,'2026-11-10 01:28:33','2026-12-20 14:37:34',8),(5,'Wortel',12000,'Sayuran Segar',24,1,'Wortel segar dengan rasa manis alami.','kg',1000,'products/jQS0GGgcWELLwmkCU2wfLZVziB5TTclNK4uZVqhw.jpg',NULL,0,'2026-11-10 01:28:33','2026-12-12 03:45:22',8),(6,'Tomat',28000,'Sayuran Segar',6,1,'Produk segar dari petani','kg',1000,'categories/sayuranSegar/tomatSegar.jpeg',NULL,0,'2026-11-10 01:28:33','2026-11-16 15:28:55',8),(7,'Bawang Merah',32000,'Bumbu Dapur',21,1,'Bawang merah pilihan untuk bumbu masakan.','kg',1000,'categories/kebutuhanDapur/bawangMerah.jpeg',NULL,0,'2026-11-10 01:28:33','2026-12-16 08:19:03',15),(8,'Beras',21000,'Kebutuhan Dapur',10,1,'Produk segar dari petani','kg',1000,'categories/kebutuhanDapur/beras.jpeg',NULL,0,'2026-11-10 01:28:33','2026-11-16 15:26:34',9),(10,'Cabai Rawit',10000,'Kebutuhan Dapur',10,1,'Produk segar dari petani','kg',1000,'categories/kebutuhanDapur/cabai_rawit.jpg',NULL,0,'2026-11-10 01:28:33','2026-11-10 01:28:33',NULL),(11,'Garam',10000,'Kebutuhan Dapur',10,1,'Produk segar dari petani','kg',1000,'categories/kebutuhanDapur/garam.jpeg',NULL,0,'2026-11-10 01:28:33','2026-11-10 01:28:33',NULL),(12,'Minyak Sawit',32700,'Kebutuhan Dapur',9,1,'Produk segar dari petani','Liter',950,'categories/kebutuhanDapur/minyakSawit.jpeg',NULL,0,'2026-11-10 01:28:33','2026-12-16 07:50:52',9),(13,'Telur Ayam',32000,'Kebutuhan Dapur',10,1,'Produk segar dari petani','kg',1000,'categories/kebutuhanDapur/telurAyam.jpeg',NULL,1,'2026-11-10 01:28:33','2026-11-16 15:21:35',9),(14,'Tepung Terigu',15000,'Kebutuhan Dapur',10,1,'Produk segar dari petani','kg',1000,'categories/kebutuhanDapur/tepungTerigu.jpeg',NULL,0,'2026-11-10 01:28:33','2026-11-16 15:22:28',9),(16,'Bibit Cabai',10000,'Kebutuhan Tani',10,1,'Produk segar dari petani','kg',1000,'categories/kebutuhanTani/bibitCabai.jpeg',NULL,0,'2026-11-10 01:28:33','2026-11-10 01:28:33',NULL),(17,'Pupuk',10000,'Kebutuhan Tani',2,0,'Produk segar dari petani','kg',1000,'categories/kebutuhanTani/pupuk.jpeg',NULL,0,'2026-11-10 01:28:33','2026-11-16 12:01:44',10),(18,'Bayam Hijau',5000,'Sayuran Segar',38,1,'Bayam hijau segar, cocok untuk sayur bening.','ikat',250,'products/7RGwtGp8hU5pkUmz19obcKCUnn4Dh8fwqc4OSObh.jpg',NULL,1,'2026-11-11 00:16:39','2026-12-17 06:17:12',8),(26,'Cabai Rawit Merah',45000,'Bumbu Dapur',14,1,'Cabai rawit merah segar dengan rasa pedas.','kg',1000,'products/LjqymlDRlhrzxAxKha3FoaEOYfvCABS3rKC345DI.jpg',NULL,1,'2026-11-11 00:16:39','2026-12-20 14:33:35',15),(27,'Bawang Putih',30000,'Bumbu Dapur',24,1,'Bawang putih kering untuk kebutuhan dapur.','kg',1000,'products/FmhM8Py1jvhPYsn9jzGbf8WszVccc7LpSKRIucQu.webp',NULL,0,'2026-11-11 00:16:39','2026-11-16 15:23:43',15),(31,'Tomat Merah',10000,'Sayuran Segar',30,1,'Tomat merah matang untuk masakan dan sambal.','kg',1000,NULL,NULL,1,'2026-11-16 15:43:49','2026-11-16 15:43:49',8),(32,'Pisang Ambon',18000,'Buah Segar',20,1,'Pisang Ambon matang dengan rasa manis.','sisir',1000,NULL,NULL,1,'2026-11-16 15:43:49','2026-11-16 15:43:49',13),(33,'Jeruk Manis',16000,'Buah Segar',30,1,'Jeruk manis segar dan kaya vitamin C.','kg',1000,NULL,NULL,1,'2026-11-16 15:43:49','2026-11-16 15:43:49',13),(34,'Mangga Harum Manis',22000,'Buah Segar',18,1,'Mangga harum manis dengan daging buah lembut.','kg',1000,NULL,NULL,1,'2026-11-16 15:43:49','2026-11-16 15:43:49',13),(35,'Kentang Dieng',17000,'Umbi',28,1,'Kentang pilihan untuk aneka hidangan.','kg',1000,NULL,NULL,0,'2026-11-16 15:43:49','2026-11-16 15:43:49',14),(36,'Singkong',8000,'Umbi',25,1,'Singkong segar untuk direbus atau diolah.','kg',1000,NULL,NULL,0,'2026-11-16 15:43:49','2026-11-16 15:43:49',14),(37,'Beras Pandan Wangi',68000,'Biji-Bijian',40,1,'Beras pandan wangi pulen dengan aroma harum.','kg',1000,NULL,NULL,0,'2026-11-16 15:43:49','2026-11-16 15:43:49',16),(38,'Jagung Pipil',14000,'Biji-Bijian',30,1,'Jagung pipil kering untuk bahan pangan dan pakan.','kg',1000,NULL,NULL,0,'2026-11-16 15:43:49','2026-11-16 15:43:49',16),(39,'Pupuk Kompos Organik',15000,'Hasil Tani Lainnya',50,1,'Pupuk kompos organik untuk membantu menyuburkan tanah.','kg',1000,NULL,NULL,0,'2026-11-16 15:43:49','2026-11-16 15:43:49',17);
/*!40000 ALTER TABLE `products` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Dumping data for table `couriers`
--

LOCK TABLES `couriers` WRITE;
/*!40000 ALTER TABLE `couriers` DISABLE KEYS */;
INSERT INTO `couriers` (`id`, `nama`, `kode`, `tipe`, `wilayah`, `tarif`, `aktif`, `deleted_at`, `created_at`, `updated_at`) VALUES (1,'Kurir Toko Area Dekat',NULL,'internal',NULL,10000,1,NULL,'2026-11-09 16:41:19','2026-11-16 15:43:49'),(2,'Kurir Toko Area Jauh',NULL,'internal',NULL,20000,1,NULL,'2026-11-09 16:41:19','2026-11-16 15:43:49'),(3,'Kurir Toko Area Sedang',NULL,'internal',NULL,15000,1,NULL,'2026-11-11 00:16:39','2026-11-16 15:43:49'),(4,'JNE','jne','external',NULL,0,1,NULL,'2026-12-12 03:11:10','2026-12-12 03:11:10'),(5,'POS Indonesia','pos','external',NULL,0,1,NULL,'2026-12-12 03:11:10','2026-12-12 03:11:10'),(6,'TIKI','tiki','external',NULL,0,1,NULL,'2026-12-12 03:11:10','2026-12-12 03:11:10'),(7,'SiCepat Express','sicepat','external',NULL,0,1,NULL,'2026-12-12 03:11:10','2026-12-12 03:11:10'),(8,'J&T Express','jnt','external',NULL,0,1,NULL,'2026-12-12 03:11:10','2026-12-12 03:11:10');
/*!40000 ALTER TABLE `couriers` ENABLE KEYS */;
UNLOCK TABLES;
/*!40103 SET TIME_ZONE=@OLD_TIME_ZONE */;

/*!40101 SET SQL_MODE=@OLD_SQL_MODE */;
/*!40014 SET FOREIGN_KEY_CHECKS=@OLD_FOREIGN_KEY_CHECKS */;
/*!40014 SET UNIQUE_CHECKS=@OLD_UNIQUE_CHECKS */;
/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */;
/*!40111 SET SQL_NOTES=@OLD_SQL_NOTES */;

-- Dump completed on 2026-12-22  0:09:36
