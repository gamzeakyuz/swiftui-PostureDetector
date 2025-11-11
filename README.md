# 🧍‍♀️ Posture Vision – SwiftUI ile Gerçek Zamanlı Duruş Takip Uygulaması

> SwiftUI + Vision + AVFoundation kullanarak geliştirilen, kullanıcının **kamera üzerinden duruşunu analiz eden**, **kamburluk**, **baş önde durma** ve **yana eğilme** gibi postür bozukluklarını tespit eden bir iOS uygulaması.

---

## 🎯 Özellikler

- 📸 **Gerçek Zamanlı Kamera Analizi**  
  Vision framework ile canlı kameradan iskelet eklemleri tespit edilir.  

- 🧠 **Otomatik Kalibrasyon Sistemi**  
  Kullanıcı birkaç saniye dik durduğunda referans pozisyon otomatik olarak belirlenir.

- 🦴 **İskelet Overlay**  
  Kamera görüntüsü üzerinde eklemler ve bağlantılar çizilerek duruş görsel olarak gösterilir.

- ⚙️ **Canlı Ayar Menüsü (Gear Menü)**  
  - Analizi başlat/durdur  
  - Titreşimli uyarı aç/kapat  
  - Kamera ön/arka değiştir  

- 📳 **Titreşimli Uyarılar**  
  Duruş bozulduğunda kullanıcıya haptic feedback ile uyarı gönderilir.

- 🌈 **Modern SwiftUI Arayüzü**  
  Şık butonlar, canlı renk geçişleri ve dinamik animasyonlu menü geçişleri içerir.

---

## 🧩 Kullanılan Teknolojiler

| Framework / Teknoloji | Açıklama |
|------------------------|----------|
| **SwiftUI** | Modern UI framework, dinamik ve deklaratif arayüz |
| **AVFoundation** | Kamera erişimi ve canlı görüntü işleme |
| **Vision** | İnsan vücudu iskelet tespiti (VNDetectHumanBodyPoseRequest) |
| **CoreHaptics / UIKit** | Titreşimli geri bildirim sistemi |
| **Combine** | Reactive veri akışı ve state yönetimi |

---

## 🧠 Nasıl Çalışır?

1. **Kamera izni** istenir ve kullanıcı görüntüsü alınır.  
2. Vision framework, kullanıcının **omuz, boyun ve kalça eklemlerini** algılar.  
3. Kullanıcı “Kalibre Et” düğmesine bastığında, sistem referans pozisyonu (doğru duruş) hesaplar.  
4. Gerçek zamanlı olarak omuz-boyun oranları incelenir:  
   - **Kamburluk (Slouch)**  
   - **Başın öne eğilmesi (Tech Neck)**  
   - **Eğimli duruş (Tilt)**  
5. Tolerans değerlerini aşarsa, kullanıcı uyarılır (ekranda ve titreşimle).

---
