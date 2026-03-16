import { http } from '@kit.NetworkKit'
import { router } from '@kit.ArkUI'

@Entry
@Component
struct NetworkTest {
  @State networkStatus: string = '正在检测网络状态...'
  @State isTesting: boolean = true

  aboutToAppear() {
    this.testNetwork()
  }

  async testNetwork() {
    try {
      const request = http.createHttp();
      
      // 测试多个端点，包括天气API的具体端点
      const testUrls: Array<string> = [
        'https://www.huawei.com',
        'https://weather-api.cloud.huawei.com',
        'https://weather-api.cloud.huawei.com/v1/weather/live/basic',
        'https://www.baidu.com'
      ];

      let successCount = 0;
      
      for (const url of testUrls) {
        try {
          this.networkStatus = `正在测试连接: ${url}`;
          const result = await request.request(url, {
            method: http.RequestMethod.GET,
            connectTimeout: 5000,
            readTimeout: 5000
          });
          
          if (result.responseCode === 200) {
            successCount++;
            console.log(`连接 ${url} 成功`);
          }
        } catch (error) {
          console.log(`连接 ${url} 失败:`, error);
        }
      }

      if (successCount > 0) {
        this.networkStatus = `网络连接正常 (${successCount}/${testUrls.length} 测试通过)`;
      } else {
        this.networkStatus = '网络连接失败，请检查模拟器网络设置';
      }
      
    } catch (error) {
      this.networkStatus = '网络测试异常: ' + (error as Error).message;
    } finally {
      this.isTesting = false;
    }
  }

  build() {
    Column() {
      Text('网络诊断')
        .fontSize(24)
        .fontWeight(FontWeight.Bold)
        .margin({ bottom: 30 })

      if (this.isTesting) {
        LoadingProgress()
          .color(Color.Blue)
          .margin({ bottom: 20 })
      }

      Text(this.networkStatus)
        .fontSize(16)
        .textAlign(TextAlign.Center)
        .margin({ bottom: 20 })

      Button('重新测试')
        .onClick(() => {
          this.isTesting = true
          this.testNetwork()
        })
        .margin({ bottom: 10 })

      Button('返回')
        .onClick(() => {
          router.back()
        })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .padding(20)
  }
}