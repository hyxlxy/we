import http from '@ohos.net.http';
interface RealtimeWeather {
  text: string;
  temp: number;
  feels_like: number;
  rh: number;
  wind_dir: string;
  wind_speed: number;
  wind_class: string;
  brief: string;
  detail: string;
}
interface WeatherLocation {
  areacode: string;
  name: string;
  country: string;
  path: string;
}
interface GeneratedTypeLiteralInterface_1 {
  location: WeatherLocation;
  realtime: RealtimeWeather;
}
interface WeatherApiResponse {
  status: number;
  result: GeneratedTypeLiteralInterface_1;
}
@Entry
@Component
struct ApiSpaceWeatherIndex {
  @State inputAreaCode: string = '101010100';
  @State weatherResult: string = '请输入城市代码查询天气';
  @State isLoading: boolean = false;
  private readonly API_KEY: string = '95zymyj9wi104lsd476o4d5hsu6fc55p';
  private readonly BASE_URL: string = 'https://eolink.o.apispace.com/456456/weather/v001/now';
  build() {
    Column({ space: 20 }) {
      Text('全国实时天气查询')
        .fontSize(30)
        .fontWeight(FontWeight.Bold)
        .margin({ top: 50 });
      Column({ space: 12 }) {
        Text('城市代码 (Areacode)')
          .fontSize(16)
          .width('90%')
          .textAlign(TextAlign.Start);

        TextInput({ text: this.inputAreaCode, placeholder: '例如: 101010100 (北京)' })
          .onChange((value: string) => {
            this.inputAreaCode = value;
          })
          .width('90%')
          .height(50);
      }
      .width('100%');
      Button(this.isLoading ? '查询中...' : '查询实时天气')
        .onClick(() => {
          this.queryWeather();
        })
        .width('90%')
        .height(55)
        .fontSize(18)
        .enabled(!this.isLoading);
      Scroll() {
        Text(this.weatherResult)
          .fontSize(18)
          .padding(20)
          .width('100%')
          .textAlign(TextAlign.Start);
      }
      .layoutWeight(1)
      .width('90%')
      .backgroundColor('#F8F8F8')
      .borderRadius(12);
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#FFFFFF');
  }
  async queryWeather() {
    if (!this.inputAreaCode || this.inputAreaCode.trim() === '') {
      this.weatherResult = '请输入有效的城市代码';
      return;
    }
    this.isLoading = true;
    this.weatherResult = '正在请求天气数据...';
    let httpRequest = http.createHttp();
    try {
      let requestUrl = `${this.BASE_URL}?areacode=${this.inputAreaCode.trim()}`;
      let response: http.HttpResponse = await httpRequest.request(requestUrl, {
        method: http.RequestMethod.GET,
        header: {
          'X-APISpace-Token': this.API_KEY,
          'Accept': 'application/json'
        },
        expectDataType: http.HttpDataType.OBJECT,
        readTimeout: 10000,
        connectTimeout: 10000
      });
      if (response.responseCode === 200) {
        let data = response.result as WeatherApiResponse;
        if (data?.status === 0 && data?.result?.location && data?.result?.realtime) {
          const GeneratedDestructObj_1 = data.result;
          const location = GeneratedDestructObj_1.location;
          const realtime = GeneratedDestructObj_1.realtime;
          this.weatherResult =
            ` 城市：${location.name}\n` +
              `温度：${realtime.temp}℃\n` +
              `体感温度：${realtime.feels_like}℃\n` +
              `天气：${realtime.text}\n` +
              `风向：${realtime.wind_dir}\n` +
              `风力：${realtime.wind_class}\n` +
              `湿度：${realtime.rh}%\n` +
              `风速：${realtime.wind_speed}m/s\n\n` +
              `空气质量：${realtime.brief}\n` +
              `详情：${realtime.detail}`;
        } else {
          this.weatherResult = `接口返回异常：\n状态码：${data?.status}\n返回内容：${JSON.stringify(data)}`;
        }
      }
      else if (response.responseCode === 401) {
        this.weatherResult = `鉴权失败（401），请检查：
1. API Key是否正确、是否开通了该天气接口
2. 接口剩余调用次数是否充足
3. Key是否过期/被禁用
服务器返回详情：${JSON.stringify(response.result)}`;
      }
      else {
        this.weatherResult = `请求失败，HTTP状态码：${response.responseCode}\n响应详情：${JSON.stringify(response.result)}`;
      }
    } catch (err) {
      let error = err as Error;
      this.weatherResult = `网络请求异常：${error.message}\n请检查网络连接、应用网络权限`;
    } finally {
      this.isLoading = false;
      httpRequest.destroy();
    }
  }
}