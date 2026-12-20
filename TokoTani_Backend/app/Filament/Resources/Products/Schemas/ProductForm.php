<?php

namespace App\Filament\Resources\Products\Schemas;

use App\Models\Category;
use Filament\Forms\Components\DateTimePicker;
use Filament\Forms\Components\FileUpload;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\Textarea;
use Filament\Forms\Components\TextInput;
use Filament\Forms\Components\Toggle;
use Filament\Schemas\Components\Utilities\Get;
use Filament\Schemas\Schema;
use Illuminate\Support\Carbon;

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
                    ->minValue(0)
                    ->rule(static function (Get $get): \Closure {
                        return static function (string $attribute, mixed $value, \Closure $fail) use ($get): void {
                            $diskon = $get('harga_diskon');
                            if ($value === null || $value === '' || blank($diskon)) {
                                return;
                            }
                            if ((int) $value <= (int) $diskon) {
                                $fail('Harga normal harus lebih besar dari harga diskon.');
                            }
                        };
                    }),
                TextInput::make('harga_diskon')
                    ->label('Harga Diskon / Promo')
                    ->numeric()
                    ->prefix('Rp')
                    ->nullable()
                    ->minValue(1)
                    ->helperText('Kosongkan bila tidak ada diskon. Harga diskon harus lebih kecil dari harga normal dan berlaku selama periode promo.')
                    ->rule(static function (Get $get): \Closure {
                        return static function (string $attribute, mixed $value, \Closure $fail) use ($get): void {
                            if ($value === null || $value === '') {
                                return;
                            }
                            $harga = (int) $get('harga');
                            if ($harga > 0 && (int) $value >= $harga) {
                                $fail('Harga diskon harus lebih kecil dari harga normal.');
                            }
                        };
                    }),
                DateTimePicker::make('promo_mulai')
                    ->label('Mulai Promo')
                    ->seconds(false)
                    ->nullable()
                    ->helperText('Kosongkan bila promo langsung berlaku.'),
                DateTimePicker::make('promo_selesai')
                    ->label('Selesai Promo')
                    ->seconds(false)
                    ->nullable()
                    ->helperText('Kosongkan bila promo tidak memiliki batas akhir.')
                    ->rule(static function (Get $get): \Closure {
                        return static function (string $attribute, mixed $value, \Closure $fail) use ($get): void {
                            $mulai = $get('promo_mulai');
                            if (blank($value) || blank($mulai)) {
                                return;
                            }
                            try {
                                $mulaiDate = Carbon::parse($mulai);
                                $selesaiDate = Carbon::parse($value);
                            } catch (\Throwable) {
                                return;
                            }
                            if ($selesaiDate->lt($mulaiDate)) {
                                $fail('Tanggal selesai promo tidak boleh sebelum tanggal mulai.');
                            }
                        };
                    }),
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
