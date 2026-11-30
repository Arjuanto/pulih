<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Run the migrations.
     */
    public function up(): void
    {
        Schema::create('reports', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->string('upload_key_hash', 64);
            $table->enum('category', ['Kolong', 'Lahan gundul', 'Longsor']);
            $table->unsignedTinyInteger('danger');
            $table->string('description', 2000)->default('');
            $table->double('latitude');
            $table->double('longitude');
            $table->double('accuracy');
            $table->boolean('anonymous');
            $table->enum('status', ['menunggu', 'terverifikasi', 'ditolak'])->default('menunggu');
            $table->timestamp('client_updated_at', 6);
            $table->timestamps(6);
            $table->softDeletes('deleted_at', 6);
        });
        Schema::create('report_photos', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->foreignUuid('report_id')->constrained();
            $table->string('path');
            $table->timestamps(6);
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('report_photos');
        Schema::dropIfExists('reports');
    }
};
