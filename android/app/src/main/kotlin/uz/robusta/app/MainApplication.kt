package uz.robusta.app

import android.app.Application
import android.content.pm.PackageManager
import com.yandex.mapkit.MapKitFactory

/// Sets the Yandex MapKit key before any map is shown. The key is put into
/// the manifest at build time from YANDEX_MAPKIT_API_KEY (local.properties).
class MainApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        val meta = packageManager
            .getApplicationInfo(packageName, PackageManager.GET_META_DATA)
            .metaData
        MapKitFactory.setApiKey(meta?.getString(KEY).orEmpty())
    }

    private companion object {
        const val KEY = "uz.robusta.app.YANDEX_MAPKIT_API_KEY"
    }
}
