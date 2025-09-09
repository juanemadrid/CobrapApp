// index.js en tu carpeta functions
const functions = require("firebase-functions");
const admin = require("firebase-admin");

admin.initializeApp();
const db = admin.firestore();

// Función programada cada 15 días (medianoche UTC)
exports.notificarClientesEnMora = functions.pubsub
  .schedule("0 0 */15 * *") // cada 15 días
  .timeZone("America/Bogota")
  .onRun(async (context) => {
    console.log("🚀 Iniciando notificación de clientes en mora...");

    try {
      // 1️⃣ Obtener clientes en mora
      const snapshot = await db.collection("clientes")
        .where("enMora", "==", true)
        .get();

      if (snapshot.empty) {
        console.log("✅ No hay clientes en mora");
        return null;
      }

      // 2️⃣ Construir mensaje
      let cuerpo = "";
      snapshot.forEach(doc => {
        const cliente = doc.data();
        const nombre = cliente.nombre || "Cliente";
        const dias = cliente.diasMora || 0;
        cuerpo += `${nombre} tiene ${dias} días en mora\n`;
      });

      // 3️⃣ Obtener tokens FCM activos
      const tokensSnapshot = await db.collection("destinatarios_notif")
        .where("activo", "==", true)
        .get();

      if (tokensSnapshot.empty) {
        console.log("❌ No hay tokens registrados para enviar notificaciones");
        return null;
      }

      const tokens = tokensSnapshot.docs.map(doc => doc.id);

      // 4️⃣ Enviar notificación FCM a todos los tokens
      const message = {
        notification: {
          title: "Recordatorio: Clientes en Mora",
          body: cuerpo,
        },
        android: {
          priority: "high",
        },
        apns: {
          payload: {
            aps: {
              sound: "default",
            },
          },
        },
        tokens: tokens,
      };

      const response = await admin.messaging().sendMulticast(message);
      console.log(`✅ Notificaciones enviadas: ${response.successCount} éxitos, ${response.failureCount} fallos`);

      return null;
    } catch (error) {
      console.error("❌ Error enviando notificaciones:", error);
      return null;
    }
  });
