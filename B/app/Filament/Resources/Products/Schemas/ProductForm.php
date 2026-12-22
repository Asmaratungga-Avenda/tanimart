<?php

namespace App\Filament\Resources\Products\Schemas;

use App\Models\Category;
use Filament\Forms\Components\FileUpload;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\Textarea;
use Filament\Forms\Components\TextInput;
use Filament\Forms\Components\Toggle;
use Filament\Schemas\Schema;

class ProductForm
{
    public static function configure(Schema $schema): Schema
    {
        return $schema
            ->components([
                FileUpload::make('gambar')
                    ->label('Foto Produk')
                    ->image()
                    ->disk('public')
                    ->directory('products')
                    ->visibility('public')
                    ->imagePreviewHeight(250)
                    ->maxSize(10240)
                    ->columnSpanFull(),
                TextInput::make('image_path')
                    ->label('Path Aset Gambar (Flutter)')
                    ->placeholder('assets/images/categories/sayuran_segar/produk/bayam-hijau.png')
                    ->helperText('Isi path aset lokal aplikasi. Kosongkan untuk memakai fallback otomatis.')
                    ->nullable()
                    ->maxLength(255)
                    ->columnSpanFull(),
                TextInput::make('nama')
                    ->label('Nama Produk')
                    ->required()
                    ->maxLength(255),
                Select::make('kategori')
                    ->label('Kategori')
                    ->required()
                    ->options(function () {
                        return Category::pluck('nama_kategori', 'nama_kategori')->toArray();
                    })
                    ->searchable(),
                TextInput::make('harga')
                    ->label('Harga')
                    ->required()
                    ->numeric()
                    ->prefix('Rp')
                    ->minValue(0),
                TextInput::make('stok')
                    ->label('Stok')
                    ->required()
                    ->numeric()
                    ->minValue(0)
                    ->default(0),
                TextInput::make('satuan_jual')
                    ->label('Satuan Jual')
                    ->placeholder('Contoh: ikat, kg, liter, pak')
                    ->required()
                    ->maxLength(50),
                TextInput::make('berat_gram')
                    ->label('Berat per Satuan (gram)')
                    ->helperText('Dipakai untuk menghitung ongkir. Isi berat bersih + kemasan dalam gram, misalnya 1000 untuk 1 kg.')
                    ->numeric()
                    ->required()
                    ->minValue(1)
                    ->maxValue(100000),
                Toggle::make('tersedia')
                    ->label('Tersedia untuk Dijual')
                    ->default(true),
                Toggle::make('mudah_rusak')
                    ->label('Mudah Rusak (Wajib Same-Day)')
                    ->helperText('Jika aktif, pemesanan hanya diizinkan untuk pengantaran pada hari yang sama.')
                    ->default(false),
                Textarea::make('deskripsi')
                    ->label('Deskripsi Produk')
                    ->nullable()
                    ->columnSpanFull(),
            ]);
    }
}
