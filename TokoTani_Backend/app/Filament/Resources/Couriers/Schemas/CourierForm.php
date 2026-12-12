<?php

namespace App\Filament\Resources\Couriers\Schemas;

use App\Models\Courier;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\TextInput;
use Filament\Forms\Components\Toggle;
use Filament\Schemas\Components\Utilities\Get;
use Filament\Schemas\Schema;

class CourierForm
{
    public static function configure(Schema $schema): Schema
    {
        return $schema
            ->components([
                TextInput::make('nama')
                    ->label('Nama Kurir')
                    ->required()
                    ->maxLength(255),
                Select::make('tipe')
                    ->label('Jenis Kurir')
                    ->options([
                        Courier::TIPE_INTERNAL => 'Kurir Internal (tarif tetap)',
                        Courier::TIPE_EXTERNAL => 'Kurir Eksternal (RajaOngkir)',
                    ])
                    ->default(Courier::TIPE_INTERNAL)
                    ->required()
                    ->native(false),
                TextInput::make('kode')
                    ->label('Kode RajaOngkir')
                    ->placeholder('Contoh: jne, pos, tiki, sicepat, jnt')
                    ->helperText('Wajib untuk kurir eksternal. Kosongkan untuk kurir internal. Kode didukung: '.implode(', ', config('shipping.supported_couriers')))
                    ->maxLength(20)
                    ->nullable()
                    ->required(fn (Get $get): bool => $get('tipe') === Courier::TIPE_EXTERNAL)
                    ->unique(ignoreRecord: true)
                    ->rules(fn (Get $get): array => $get('tipe') === Courier::TIPE_EXTERNAL
                        ? ['alpha_dash', 'in:'.implode(',', config('shipping.supported_couriers'))]
                        : [])
                    ->dehydrateStateUsing(fn ($state) => filled($state) ? strtolower(trim((string) $state)) : null),
                TextInput::make('tarif')
                    ->label('Tarif Pengiriman')
                    ->numeric()
                    ->prefix('Rp')
                    ->default(0)
                    ->minValue(0)
                    ->required(fn (Get $get): bool => $get('tipe') !== Courier::TIPE_EXTERNAL)
                    ->helperText('Untuk kurir eksternal, tarif dihitung RajaOngkir; nilai 0 tidak dipakai.')
                    ->dehydrateStateUsing(fn ($state) => $state === null || $state === '' ? 0 : (int) $state),
                Toggle::make('aktif')
                    ->label('Status Aktif')
                    ->default(true),
            ]);
    }
}
