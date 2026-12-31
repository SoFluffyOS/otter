package dev.sofluffy.otter

import android.app.backup.BackupAgent
import android.app.backup.BackupDataInput
import android.app.backup.BackupDataOutput
import android.app.backup.FullBackupDataOutput
import android.content.Context
import android.os.ParcelFileDescriptor
import java.io.File

/**
 * What Android's own backup may copy, to the person's Google account or
 * straight to a new phone: nothing, until they turn it on in
 * Settings > Backup. Then their notes and Otter's settings.
 *
 * Debian, Windows and other files stay out in any case. They are far over
 * the 25 MB Android copies, and one byte more means it copies nothing.
 */
class Backup : BackupAgent() {
    override fun onFullBackup(data: FullBackupDataOutput) {
        if (!isOn(this)) return
        for (file in files(this)) fullBackupFile(file, data)
    }

    // Only for apps that save key by key. Otter's backup is whole files.
    override fun onBackup(old: ParcelFileDescriptor?, data: BackupDataOutput?, new: ParcelFileDescriptor?) = Unit
    override fun onRestore(data: BackupDataInput?, version: Int, new: ParcelFileDescriptor?) = Unit

    companion object {
        private const val NAME = "backup"
        private const val ON = "on"

        private fun choice(context: Context) =
            context.getSharedPreferences(NAME, Context.MODE_PRIVATE)

        fun isOn(context: Context): Boolean = choice(context).getBoolean(ON, false)

        /** Whether the choice was written down. */
        fun turn(context: Context, on: Boolean): Boolean =
            choice(context).edit().putBoolean(ON, on).commit()

        /** The notes, the settings and this choice itself. */
        fun files(context: Context): List<File> {
            val notes = File(context.filesDir, "Files/Notes").walkTopDown()
            val settings = File(context.filesDir, "datastore").walkTopDown()
            val choice = File(context.dataDir, "shared_prefs/$NAME.xml")
            return (notes + settings + choice).filter { it.isFile }.toList()
        }
    }
}
