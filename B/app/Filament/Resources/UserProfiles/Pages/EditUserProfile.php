<?php

namespace App\Filament\Resources\UserProfiles\Pages;

use App\Filament\Resources\UserProfiles\Schemas\UserForm;
use Filament\Forms\Components\Tab;
use Filament\Forms\Form;
use Filament\Pages\Page;
use Filament\Schemas\Schema;

class EditUserProfile extends Page
{
    protected static ?string $title = 'Profil Saya';

    protected ?Form $form = null;

    protected string $view = 'filament.user-profiles.edit';

    public function form(Schema $schema): Schema
    {
        return UserForm::configure($schema);
    }

    public function save(): void
    {
        $this->form->getState();

        $this->form->validate();

        $this->form->save();

        $this->notify('Profil berhasil diperbarui.', 'success');

        $this->redirect('filament.resources.user-profiles.index');
    }

    protected function mutateFormDataBeforeSave(array $data): array
    {
        // Pastikan avatar yang diupload disimpan dengan path yang benar
        return $data;
    }
}