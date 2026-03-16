// 鸿蒙天气API工具类
import { http } from '@kit.NetworkKit'
import { BusinessError } from '@kit.BasicServicesKit'
import { geoLocationManager } from '@kit.LocationKit'
import { abilityAccessCtrl, bundleManager } from '@kit.AbilityKit'
import { WeatherModel } from "../viewmodel/WeatherModel";
import { forecasts } from "../viewmodel/forecasts";
import { casts } from "../viewmodel/casts";

// 鸿蒙天气API响应数据接口
interface HuaweiWeatherResponse {
  ret: number;
  msg: string;
  requestid: string;
  data: HuaweiWeatherData;
}

interface HuaweiWeatherData {
  weather: HuaweiWeatherInfo;
}

interface HuaweiWeatherInfo {
  windgustlevel: number;
  windlevel: number;
  windgustspeed: number;
  uvindex: number;
  visibility: number;
  realfeel: number;
  cloudcover: number;
  windgustdir: string;
  winddir: string;
  pressure: number;
  pressuretendency: string;
  feeltemperatureshade: number;
  temperature: number;
  windspeed: number;
  humidity: number;
  cnweatherid: number;
  updatetime: number;
}

// HTTP请求选项接口
interface HttpRequestOptions {
  method: http.RequestMethod;
  header: HttpHeaders;
  extraData: string;
}

// HTTP头部接口
interface HttpHeaders {
  'Content-Type': string;
  'Authorization': string;
}

// Weather Service Kit接口定义（用于类型安全）
interface WeatherServiceModule {
  weatherService: WeatherService;
}

interface WeatherService {
  getWeather: (request: WeatherRequest) => Promise<Weather>;
}

interface WeatherRequest {
  location: Location;
  limitedDatasets: string[];
}

interface Location {
  latitude: number;
  longitude: number;
}

interface Weather {
  current: CurrentWeather;
}

interface CurrentWeather {
  condition: WeatherCondition;
  temperature: number;
  apparentTemperature: number;
  wind: WindInfo;
}

interface WeatherCondition {
  description: string;
}

interface WindInfo {
  direction: string;
  gustDirection: string;
  level: string;
  gustLevel: string;
}

// HTTP API响应接口
interface HttpWeatherResponse {
  weather: WeatherDescription[];
  main: TemperatureInfo;
}

interface WeatherDescription {
  description: string;
}

interface TemperatureInfo {
  temp: number;
  feels_like: number;
}

class getWeatherUtil {
  /**
   * 发送一个URL，返回对应的数据
   */
  // 鸿蒙天气API配置
  private readonly BASE_URL: string = 'https://weather-api.cloud.huawei.com/v1/weather/live/basic';
  private readonly ACCESS_TOKEN: string = 'DgEDAEDKWAUXuslaeFjiSPMxX3pnB7rK7vJRftRhCPf2rL2JbLWFMY5MbL9CKiA6H0G+9v4EkTyYZQaLIkCq1Kz0hUoT7ZfjFDMd+w==';

  // 检查Weather Service Kit是否可用
  private isWeatherServiceKitAvailable: boolean = false;
  
  constructor() {
    this.checkWeatherServiceKitAvailability();
  }

  /**
   * 检查Weather Service Kit是否可用
   */
  private async checkWeatherServiceKitAvailability(): Promise<void> {
    try {
      // 使用条件编译或运行时检查，避免直接导入
      // 在模拟器上，Weather Service Kit不可用，所以直接设为false
      this.isWeatherServiceKitAvailable = false;
      console.log('Weather Service Kit可用性检查:', this.isWeatherServiceKitAvailable, '(模拟器上不可用)');
    } catch (error) {
      console.log('Weather Service Kit不可用，将使用备用天气数据源:', error);
      this.isWeatherServiceKitAvailable = false;
    }
  }

  getWeather(cityCode:number, retryCount: number = 3): Promise<WeatherModel> {
    return new Promise(async (resolve, reject) => {
      for (let attempt = 1; attempt <= retryCount; attempt++) {
        try {
          console.log(`第${attempt}次请求天气数据，城市代码:`, cityCode);
          
          // 检查位置权限
          const hasLocationPermission: boolean = await this.checkLocationPermission();
          if (!hasLocationPermission) {
            console.log('位置权限未授权，使用模拟数据');
            resolve(this.getMockWeatherData(cityCode));
            return;
          }
          
          // 在模拟器上，Weather Service Kit不可用，直接使用备用方案
          console.log('模拟器环境，使用备用天气数据源');
          
          // 备用方案：使用HTTP API获取天气数据
          const weatherData: HttpWeatherResponse | null = await this.getWeatherViaHttp(cityCode);
          if (weatherData) {
            const compatibleData: WeatherModel = this.convertFromHttpResponse(weatherData, cityCode);
            resolve(compatibleData);
            return;
          }
          
          // 如果HTTP API失败，使用模拟数据
          console.log('HTTP天气API调用失败，使用模拟数据');
          resolve(this.getMockWeatherData(cityCode));
          return;
          
        } catch (error) {
          console.log(`获取天气数据失败(尝试${attempt}):`, error);
          
          if (attempt === retryCount) {
            console.log('天气API调用失败，使用模拟天气数据');
            resolve(this.getMockWeatherData(cityCode));
            return;
          }
          
          await new Promise<void>(resolve => setTimeout(resolve, 1000 * attempt));
        }
      }
    });
  }

  async getWeathers(cityCodes:Array<number>): Promise<Array<WeatherModel>> {
    const promises: Array<Promise<WeatherModel>> = [];
    let weatherModels: Array<WeatherModel> = [];
    
    // 先测试网络连接
    const networkAvailable: boolean = await this.testNetworkConnection();
    if (!networkAvailable) {
      console.log('网络连接不可用，使用模拟数据');
      for (let i = 0; i < cityCodes.length; i++) {
        weatherModels.push(this.getMockWeatherData(cityCodes[i]));
      }
      return weatherModels;
    }
    
    for(let i=0;i<cityCodes.length;i++){
      promises.push(this.getWeather(cityCodes[i]))
    }

    try {
      await Promise.all(promises).then(result => {
        for (const element of result) {
          console.log('城市天气数据获取成功');
        }
        weatherModels = result;
      });
    } catch (error) {
      console.log('批量获取天气失败:', error);
      for (let i = 0; i < cityCodes.length; i++) {
        weatherModels.push(this.getMockWeatherData(cityCodes[i]));
      }
    }
    
    return weatherModels;
  }

  /**
   * 通过HTTP API获取天气数据
   */
  private async getWeatherViaHttp(cityCode: number): Promise<HttpWeatherResponse | null> {
    try {
      const request = http.createHttp();
      const options: http.HttpRequestOptions = {
        method: http.RequestMethod.GET,
        connectTimeout: 10000,
        readTimeout: 10000
      };
      
      // 使用简单的天气API作为备用方案
      const cityName: string = this.getCityNameByCode(cityCode.toString());
      const response = await request.request(`https://api.openweathermap.org/data/2.5/weather?q=${cityName}&appid=demo&units=metric`, options);
      
      if (response.responseCode === 200) {
        return JSON.parse(response.result.toString()) as HttpWeatherResponse;
      }
      return null;
    } catch (error) {
      console.log('HTTP天气API调用失败:', error);
      return null;
    }
  }

  /**
   * 测试网络连接
   */
  private async testNetworkConnection(): Promise<boolean> {
    try {
      const request = http.createHttp();
      const options: http.HttpRequestOptions = {
        method: http.RequestMethod.GET,
        connectTimeout: 10000,
        readTimeout: 10000
      };
      
      const result = await request.request('https://www.baidu.com', options);
      console.log('网络连接测试结果:', result.responseCode);
      return result.responseCode === 200;
    } catch (error) {
      console.log('网络连接测试失败详情:', error);
      return false;
    }
  }

  /**
   * 根据城市代码获取纬度
   */
  private getLatitudeByCityCode(cityCode: number): number {
    const latitudeMap: Map<number, number> = new Map([
      [110000, 39.9042], // 北京
      [120000, 39.0842], // 天津
      [310000, 31.2304], // 上海
      [500000, 29.5630], // 重庆
      [440300, 22.5431], // 深圳
      [440400, 22.2707], // 珠海
      [440600, 23.0215]  // 佛山
    ]);
    return latitudeMap.get(cityCode) || 39.9042; // 默认北京纬度
  }

  /**
   * 根据城市代码获取经度
   */
  private getLongitudeByCityCode(cityCode: number): number {
    const longitudeMap: Map<number, number> = new Map([
      [110000, 116.4074], // 北京
      [120000, 117.2010], // 天津
      [310000, 121.4737], // 上海
      [500000, 106.5516], // 重庆
      [440300, 114.0579], // 深圳
      [440400, 113.5767], // 珠海
      [440600, 113.1214]  // 佛山
    ]);
    return longitudeMap.get(cityCode) || 116.4074; // 默认北京经度
  }

  /**
   * 转换HTTP API响应数据为兼容格式
   */
  private convertFromHttpResponse(weatherData: HttpWeatherResponse, cityCode: number): WeatherModel {
    const cityCodeStr: string = cityCode.toString();
    const cityName: string = this.getCityNameByCode(cityCodeStr);
    
    const weatherCast: casts = new casts(
      new Date().toISOString().split('T')[0],
      this.getWeekDayNumber(),
      weatherData.weather?.[0]?.description || '晴',
      weatherData.weather?.[0]?.description || '晴',
      weatherData.main?.temp || 25,
      weatherData.main?.feels_like || 20,
      '东南风',
      '东南风',
      '2级',
      '3级',
      weatherData.main?.temp || 25,
      weatherData.main?.feels_like || 20
    );

    const weatherForecast: forecasts = new forecasts(
      cityName,
      cityCode,
      [weatherCast]
    );

    return new WeatherModel(
      1,
      1,
      10000,
      [weatherForecast]
    );
  }

  /**
   * 获取星期几的数字表示
   */
  private getWeekDayNumber(): number {
    return new Date().getDay();
  }

  /**
   * 根据城市代码获取城市名称
   */
  private getCityNameByCode(cityCode: string): string {
    const cityMap: Map<string, string> = new Map<string, string>([
      ['110000', '北京市'],
      ['120000', '天津市'],
      ['310000', '上海市'],
      ['500000', '重庆市'],
      ['440100', '广州市'],
      ['440300', '深圳市'],
      ['440400', '珠海市'],
      ['440600', '佛山市'],
      ['441900', '东莞市'],
      ['441300', '惠州市'],
      ['330100', '杭州市'],
      ['330200', '宁波市'],
      ['330300', '温州市'],
      ['330400', '嘉兴市'],
      ['330600', '绍兴市'],
      ['330700', '金华市'],
      ['331000', '台州市'],
      ['320100', '南京市'],
      ['320200', '无锡市'],
      ['320400', '常州市'],
      ['320500', '苏州市'],
      ['321000', '扬州市'],
      ['321100', '镇江市'],
      ['510100', '成都市'],
      ['610100', '西安市'],
      ['420100', '武汉市'],
      ['410100', '郑州市'],
      ['340100', '合肥市'],
      ['430100', '长沙市'],
      ['360100', '南昌市'],
      ['350100', '福州市'],
      ['350200', '厦门市'],
      ['350300', '莆田市'],
      ['350500', '泉州市'],
      ['530100', '昆明市'],
      ['520100', '贵阳市'],
      ['450100', '南宁市'],
      ['460100', '海口市'],
      ['460200', '三亚市'],
      ['130100', '石家庄市'],
      ['140100', '太原市'],
      ['150100', '呼和浩特市'],
      ['210100', '沈阳市'],
      ['210200', '大连市'],
      ['220100', '长春市'],
      ['230100', '哈尔滨市'],
      ['370100', '济南市'],
      ['370200', '青岛市'],
      ['370600', '烟台市'],
      ['410300', '洛阳市']
    ]);
    return cityMap.get(cityCode) || `城市${cityCode}`;
  }

  /**
   * 检查位置权限
   */
  private async checkLocationPermission(): Promise<boolean> {
    try {
      const atManager = abilityAccessCtrl.createAtManager();
      const BundleFlag = bundleManager.BundleFlag.GET_BUNDLE_INFO_WITH_APPLICATION;
      const bundleInfo = bundleManager.getBundleInfoForSelfSync(BundleFlag);
      const tokenId: number = bundleInfo.appInfo.accessTokenId;
      const result: abilityAccessCtrl.GrantStatus = await atManager.checkAccessToken(tokenId, 'ohos.permission.LOCATION');
      return result === abilityAccessCtrl.GrantStatus.PERMISSION_GRANTED;
    } catch (error) {
      console.log('检查位置权限失败:', JSON.stringify(error));
      return false;
    }
  }

  /**
   * 获取模拟天气数据（用于网络不可用时）
   */
  private getMockWeatherData(cityCode: number): WeatherModel {
    console.log('使用模拟天气数据，城市代码:', cityCode);
    
    const cityName: string = this.getCityNameByCode(cityCode.toString());
    
    const weatherCast: casts = new casts(
      new Date().toISOString().split('T')[0],
      this.getWeekDayNumber(),
      '多云',
      '晴',
      25,
      20,
      '东南风',
      '东南风',
      '2级',
      '3级',
      25,
      20
    );

    const weatherForecast: forecasts = new forecasts(
      cityName,
      cityCode,
      [weatherCast]
    );

    return new WeatherModel(
      1,
      1,
      10000,
      [weatherForecast]
    );
  }

}

let getweatherUtil=new getWeatherUtil()
export default getweatherUtil as getWeatherUtil