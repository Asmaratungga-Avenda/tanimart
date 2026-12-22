<?php

namespace App\Filament\Resources\ProductRatings;

use App\Filament\Resources\ProductRatings\Pages\ListProductRatings;
use App\Filament\Resources\ProductRatings\Tables\ProductRatingsTable;
use App\Models\ProductRating;
use BackedEnum;
use Filament\Forms\Components\Textarea;
use Filament\Resources\Resource;
use Filament\Schemas\Schema;
use Filament\Support\Icons\Heroicon;
use Filament\Tables\Table;
use UnitEnum;

class ProductRatingResource extends Resource
{
    protected static ?string $model = ProductRating::class;

    protected static string|BackedEnum|null $navigationIcon = Heroicon::OutlinedChatBubbleLeftRight;

    protected static string|UnitEnum|null $navigationGroup = 'Manajemen Produk';

    protected static ?int $navigationSort = 4;

    protected static ?string $modelLabel = 'Ulasan Produk';

    protected static ?string $pluralModelLabel = 'Ulasan Produk';

    public static function form(Schema $schema): Schema
    {
        return $schema->components([
            Textarea::make('balasan_admin')
                ->label('Balasan Admin')
                ->rows(4)
                ->maxLength(1000),
        ]);
    }

    public static function table(Table $table): Table
    {
        return ProductRatingsTable::configure($table);
    }

    public static function getRelations(): array
    {
        return [];
    }

    public static function getPages(): array
    {
        return [
            'index' => ListProductRatings::route('/'),
        ];
    }
}
