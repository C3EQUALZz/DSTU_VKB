package com.example.netloc;
import android.app.Activity;
import android.os.Bundle;
import android.location.*;
import android.content.Context;
import android.util.Log;

public class MainActivity extends Activity {
    protected void onCreate(Bundle b) {
        super.onCreate(b);
        LocationManager lm = (LocationManager)getSystemService(Context.LOCATION_SERVICE);
        try {
            lm.addTestProvider(LocationManager.NETWORK_PROVIDER, false, false, false, false, true, true, true, Criteria.POWER_LOW, Criteria.ACCURACY_COARSE);
            lm.setTestProviderEnabled(LocationManager.NETWORK_PROVIDER, true);
            Location l = new Location(LocationManager.NETWORK_PROVIDER);
            l.setLatitude(47.2225); l.setLongitude(39.7188); l.setAccuracy(20);
            l.setTime(System.currentTimeMillis());
            l.setElapsedRealtimeNanos(android.os.SystemClock.elapsedRealtimeNanos());
            lm.setTestProviderLocation(LocationManager.NETWORK_PROVIDER, l);
            Log.i("NetLoc", "set test network ok: " + l);
        } catch (Throwable t) { Log.e("NetLoc", "err", t); }
        finish();
    }
}
