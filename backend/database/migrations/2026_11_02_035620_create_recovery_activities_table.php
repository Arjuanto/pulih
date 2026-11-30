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
        Schema::table('reports', function (Blueprint $table): void {
            $table->boolean('recovered')->default(false);
        });
        Schema::create('recovery_activities', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->foreignUuid('report_id')->constrained();
            $table->enum('type', ['penanaman', 'pagar pengaman', 'kolam ikan', 'lainnya']);
            $table->unsignedInteger('quantity');
            $table->text('note');
            $table->date('date');
            $table->string('before_path');
            $table->string('after_path');
            $table->timestamps(6);
        });
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        Schema::dropIfExists('recovery_activities');
        Schema::table('reports', function (Blueprint $table): void {
            $table->dropColumn('recovered');
        });
    }
};
