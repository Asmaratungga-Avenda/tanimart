<?php

namespace App\Filament\Resources\UserProfiles\Schemas;

use Filament\Forms\Components\FileUpload;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\TextInput;
use Filament\Forms\Components\Textarea;
use Filament\Schemas\Schema;

class UserForm
{
    public static function configure(Schema $schema): Schema
    {
        return $schema
            ->components([
                // Gambar profil
                FileUpload::make('avatar')
                    ->label('Gambar Profil')
                    ->disk('public')
                    ->directory('avatars')
                    ->image()
                    ->imagePreviewHeight(200)
                    ->imageResizeTargetWidth(1660)
                    ->imageResizeTargetHeight(1660)
                    ->imageResizeMode('contain')
                    ->acceptedFileTypes(['image/jpeg', 'image/png', 'image/webp', 'image/avif'])
                    ->maxSize(2048)
                    ->nullable(),

                // Nama asli
                TextInput::make('name')
                    ->label('Nama')
                    ->required()
                    ->maxLength(255),

                // Nama pengguna
                TextInput::make('username')
                    ->label('Nama Pengguna')
                    ->required()
                    ->maxLength(255),

                // Biodata (wajib)
                Textarea::make('bio')
                    ->label('Biodata')
                    ->required()
                    ->maxLength(500)
                    ->columnSpanFull(),

                // Email (hanya baca, tidak bisa diedit)
                TextInput::make('email')
                    ->label('Email')
                    ->readonly()
                    ->dehydrated(false)
                    ->disabled(),
                    // ->default(auth()->user()?->email) -- can be set via hydrate if needed,

                // Nomor HP (opsional)
                TextInput::make('phone')
                    ->label('Nomor HP')
                    ->nullable()
                    ->maxLength(20),

                // Jenis kelamin (opsional)
                Select::make('gender')
                    ->label('Jenis Kelamin')
                    ->options([
                        'L' => 'Laki-laki',
                        'P' => 'Perempuan',
                    ])
                    ->nullable()
                    ->searchable(),
            ]);
    }
}