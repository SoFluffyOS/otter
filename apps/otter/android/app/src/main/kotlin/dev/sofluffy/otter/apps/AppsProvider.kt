package dev.sofluffy.otter.apps

import android.content.ContentProvider
import android.content.ContentValues
import android.net.Uri
import android.os.Binder
import android.os.Bundle
import android.os.Process

/**
 * Where [AppsHelper] reports to Otter. Only the shell and root can: nobody
 * else may pose as the helper and see what is typed into apps.
 */
class AppsProvider : ContentProvider() {
    override fun onCreate() = true

    override fun call(method: String, arg: String?, extras: Bundle?): Bundle? {
        val caller = Binder.getCallingUid()
        if (caller != Process.SHELL_UID && caller != Process.ROOT_UID) throw SecurityException("Not the helper")
        if (method != ATTACH) return null
        val helper = extras?.getBinder(HELPER) ?: return null
        AppsLink.attach(IAppsHelper.Stub.asInterface(helper))
        return Bundle.EMPTY
    }

    override fun query(uri: Uri, what: Array<String>?, where: String?, args: Array<String>?, order: String?) = null
    override fun getType(uri: Uri) = null
    override fun insert(uri: Uri, values: ContentValues?) = null
    override fun delete(uri: Uri, where: String?, args: Array<String>?) = 0
    override fun update(uri: Uri, values: ContentValues?, where: String?, args: Array<String>?) = 0

    companion object {
        const val ATTACH = "attach"
        const val HELPER = "helper"
    }
}
