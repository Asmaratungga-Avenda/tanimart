<?php

namespace App\Filament\Resources\UserProfiles;

use App\Models\User;
use App\Filament\Resources\UserProfiles\Schemas\UserForm;
use Filament\Resources\Resource;
use Filament\Schemas\Schema;

class UserProfileResource extends Resource
{
    protected static ?string $model = User::class;

    protected static ?int $navigationSort = 999;

    protected static ?string $recordTitleAttribute = 'name';

    public static function form(Schema $schema): Schema
    {
        return UserForm::configure($schema);
    }

    public static function getPages(): array
    {
        return [];
    }
}